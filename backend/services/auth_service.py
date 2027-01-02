"""
Nghiệp vụ Xác thực Tài khoản AgriLib (thuần Python standard library):
- Đăng ký / Đăng nhập Email + Mật khẩu (PBKDF2-SHA256)
- Mã xác thực Email OTP 6 chữ số (45s cooldown, TTL 10 phút, khóa sau 5 lần sai)
- Gửi email tiếng Việt qua SMTP (smtplib) hoặc trả dev_preview khi chưa cấu hình SMTP
- Đăng nhập Google OAuth2 (xác minh ID Token qua Google tokeninfo hoặc verifier test)
- Đổi mật khẩu (kèm OTP + xoay vòng Bearer token) & Quên/Đặt lại mật khẩu (OTP)
"""

from __future__ import annotations

import hashlib
import hmac
import html
import json
import math
import os
import re
import secrets
import smtplib
import sqlite3
import urllib.error
import urllib.parse
import urllib.request
import uuid
from collections.abc import Callable
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage
from typing import Any

from db import DEFAULT_USER_ID, Database, hash_password, utc_now_iso, verify_password

EMAIL_REGEX = re.compile(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$"
)
USERNAME_REGEX = re.compile(r"^[a-z0-9._-]{3,32}$")
VN_PHONE_REGEX = re.compile(r"^0\d{9}$")
OTP_PURPOSES = {
    "register",
    "reset_password",
    "change_password",
    "login_google",
    "login_phone",
}
VALID_OTP_PURPOSES = OTP_PURPOSES | {"login"}
OTP_TTL_MINUTES = 10
OTP_MAX_ATTEMPTS = 5
OTP_PBKDF2_ITERATIONS = 120_000
GOOGLE_TOKENINFO_URL = "https://oauth2.googleapis.com/tokeninfo"


class AuthError(Exception):
    """Lỗi xác thực có mã HTTP status và thông điệp rõ ràng."""

    def __init__(
        self,
        message: str,
        status_code: int = 400,
        *,
        extra: dict[str, Any] | None = None,
    ) -> None:
        super().__init__(message)
        self.message = message
        self.status_code = status_code
        self.extra = extra or {}


class AuthValidationError(AuthError):
    def __init__(self, message: str, *, extra: dict[str, Any] | None = None) -> None:
        super().__init__(message, 400, extra=extra)


class AuthUnauthorizedError(AuthError):
    def __init__(self, message: str, *, extra: dict[str, Any] | None = None) -> None:
        super().__init__(message, 401, extra=extra)


class AuthNotFoundError(AuthError):
    def __init__(self, message: str, *, extra: dict[str, Any] | None = None) -> None:
        super().__init__(message, 404, extra=extra)


class AuthConflictError(AuthError):
    def __init__(self, message: str, *, extra: dict[str, Any] | None = None) -> None:
        super().__init__(message, 409, extra=extra)


class AuthRateLimitError(AuthError):
    def __init__(self, message: str, *, extra: dict[str, Any] | None = None) -> None:
        super().__init__(message, 429, extra=extra)


class AuthServiceUnavailableError(AuthError):
    def __init__(self, message: str, *, extra: dict[str, Any] | None = None) -> None:
        super().__init__(message, 503, extra=extra)


def normalize_email(email: str) -> str:
    return (email or "").strip().lower()


def validate_email(email: str) -> str:
    norm = normalize_email(email)
    if not norm or len(norm) > 254 or not EMAIL_REGEX.match(norm):
        raise AuthValidationError("Địa chỉ email không hợp lệ")
    return norm


def normalize_username(username: str) -> str:
    return (username or "").strip().lower()


def validate_username(username: str) -> str:
    norm = normalize_username(username)
    if not norm or not USERNAME_REGEX.match(norm):
        raise AuthValidationError(
            "Tên tài khoản phải từ 3–32 ký tự và chỉ gồm a-z, 0-9, dấu chấm (.), gạch dưới (_) hoặc gạch ngang (-)"
        )
    return norm


def validate_vn_phone(phone: str) -> str:
    cleaned = re.sub(r"[\s.\-()]+", "", (phone or "").strip())
    if cleaned.startswith("+84") and len(cleaned) == 12 and cleaned[3:].isdigit():
        cleaned = f"0{cleaned[3:]}"
    if not VN_PHONE_REGEX.match(cleaned):
        raise AuthValidationError(
            "Số điện thoại Việt Nam không hợp lệ (10 chữ số, VD: 0912345678 hoặc +84912345678)"
        )
    return cleaned


def validate_strong_password(password: str) -> None:
    if not isinstance(password, str) or len(password) < 8:
        raise AuthValidationError("Mật khẩu phải có ít nhất 8 ký tự")
    if len(password) > 128:
        raise AuthValidationError("Mật khẩu không được vượt quá 128 ký tự")
    if not any(ch.isalpha() for ch in password):
        raise AuthValidationError("Mật khẩu phải chứa ít nhất 1 chữ cái")
    if not any(ch.isdigit() for ch in password):
        raise AuthValidationError("Mật khẩu phải chứa ít nhất 1 chữ số")


def _parse_iso_utc(raw: str) -> datetime:
    dt = datetime.fromisoformat(raw)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _hash_otp_code(email: str, purpose: str, code: str) -> str:
    salt = secrets.token_bytes(16)
    material = f"{email}:{purpose}:{code}".encode("utf-8")
    digest = hashlib.pbkdf2_hmac("sha256", material, salt, OTP_PBKDF2_ITERATIONS)
    return f"otp_pbkdf2${OTP_PBKDF2_ITERATIONS}${salt.hex()}${digest.hex()}"


def _verify_otp_hash(email: str, purpose: str, code: str, stored: str) -> bool:
    if not stored or not stored.startswith("otp_pbkdf2$"):
        return False
    parts = stored.split("$")
    if len(parts) != 4:
        return False
    try:
        iterations = int(parts[1])
        salt = bytes.fromhex(parts[2])
        expected = bytes.fromhex(parts[3])
    except ValueError:
        return False
    material = f"{email}:{purpose}:{code}".encode("utf-8")
    actual = hashlib.pbkdf2_hmac("sha256", material, salt, iterations)
    return hmac.compare_digest(actual, expected)


def serialize_user_session(row: Any, *, include_token: bool = True) -> dict[str, Any]:
    keys = set(row.keys())
    auth_provider = (row["auth_provider"] if "auth_provider" in keys else None) or "local"
    email_verified = bool(row["email_verified"]) if "email_verified" in keys else False
    avatar_url = (row["avatar_url"] if "avatar_url" in keys else None) or ""
    has_password = bool(row["password_hash"]) if "password_hash" in keys else False
    username = (row["username"] if "username" in keys else None) or ""
    phone = (row["phone"] if "phone" in keys else None) or ""
    payload: dict[str, Any] = {
        "userId": row["id"],
        "email": row["email"] or "",
        "username": username,
        "phone": phone,
        "displayName": row["display_name"],
        "locationName": row["location_name"] or "Đà Lạt, Lâm Đồng",
        "authProvider": auth_provider,
        "emailVerified": email_verified,
        "avatarUrl": avatar_url,
        "role": row["role"] or "farmer",
        "isVerifiedExpert": bool(row["is_verified_expert"]),
        "hasPassword": has_password,
    }
    if include_token:
        payload["token"] = row["token"] or ""
    return payload


def _purpose_vi_label(purpose: str) -> str:
    if purpose == "register":
        return "đăng ký tài khoản AgriLib"
    if purpose == "reset_password":
        return "đặt lại mật khẩu AgriLib"
    if purpose == "change_password":
        return "xác nhận đổi mật khẩu AgriLib"
    if purpose == "login_google":
        return "xác thực đăng nhập Google AgriLib"
    if purpose == "login_phone":
        return "xác thực đăng nhập số điện thoại AgriLib"
    return "xác thực đăng nhập AgriLib"


def _build_otp_email_message(
    *,
    recipient: str,
    code: str,
    purpose: str,
    sender_address: str,
) -> EmailMessage:
    purpose_label = _purpose_vi_label(purpose)
    msg = EmailMessage()
    msg["Subject"] = f"[AgriLib] Mã OTP {code} — {purpose_label}"
    msg["From"] = sender_address
    msg["To"] = recipient

    plain_text = (
        f"Xin chào nhà vườn,\n\n"
        f"Mã xác thực OTP để {purpose_label} của bạn là: {code}\n"
        f"Mã có hiệu lực trong {OTP_TTL_MINUTES} phút và tối đa {OTP_MAX_ATTEMPTS} lần nhập.\n\n"
        f"Vì an toàn tài khoản, không chia sẻ mã này cho bất kỳ ai.\n"
        f"— Đội ngũ AgriLib"
    )
    safe_label = html.escape(purpose_label)
    safe_code = html.escape(code)
    html_body = f"""\
<!DOCTYPE html>
<html lang="vi">
<body style="font-family:Arial,sans-serif;background:#F4F6F4;padding:24px;color:#111C16;">
  <div style="max-width:480px;margin:0 auto;background:#FFFFFF;border:1px solid #D6E0D9;border-radius:12px;padding:24px;">
    <div style="font-size:18px;font-weight:800;color:#1B5435;margin-bottom:8px;">AgriLib · Xác thực tài khoản</div>
    <p style="font-size:14px;line-height:1.5;color:#43534A;margin:0 0 16px;">
      Bạn vừa yêu cầu mã OTP để <strong>{safe_label}</strong>. Nhập mã dưới đây vào ứng dụng:
    </p>
    <div style="background:#ECF4EF;border:1px solid #C5DACD;border-radius:8px;padding:14px;text-align:center;font-size:28px;font-weight:800;letter-spacing:6px;color:#103722;">
      {safe_code}
    </div>
    <p style="font-size:12.5px;line-height:1.5;color:#6B7C72;margin:16px 0 0;">
      Mã có hiệu lực trong {OTP_TTL_MINUTES} phút (tối đa {OTP_MAX_ATTEMPTS} lần thử). Nếu không phải bạn thực hiện, vui lòng bỏ qua email này.
    </p>
  </div>
</body>
</html>"""
    msg.set_content(plain_text)
    msg.add_alternative(html_body, subtype="html")
    return msg


def _send_via_smtp(msg: EmailMessage) -> None:
    host = os.environ.get("SMTP_HOST", "").strip()
    port_raw = os.environ.get("SMTP_PORT", "587").strip() or "587"
    try:
        port = int(port_raw)
    except ValueError as exc:
        raise AuthServiceUnavailableError("Cấu hình SMTP_PORT không hợp lệ") from exc
    user = os.environ.get("SMTP_USER", "").strip()
    password = os.environ.get("SMTP_PASS", "").strip()

    try:
        if port == 465:
            with smtplib.SMTP_SSL(host, port, timeout=10.0) as smtp:
                smtp.ehlo()
                if user and password:
                    smtp.login(user, password)
                smtp.send_message(msg)
        else:
            with smtplib.SMTP(host, port, timeout=10.0) as smtp:
                smtp.ehlo()
                if port == 587 or (user and password):
                    smtp.starttls()
                    smtp.ehlo()
                if user and password:
                    smtp.login(user, password)
                smtp.send_message(msg)
    except (smtplib.SMTPException, OSError) as exc:
        raise AuthServiceUnavailableError(
            "Không thể gửi email OTP qua SMTP, vui lòng thử lại sau"
        ) from exc


def request_email_otp(
    db: Database,
    email: str,
    purpose: str,
    *,
    cooldown_seconds: int = 45,
    allow_network: bool = True,
    email_sender: Callable[[EmailMessage], None] | None = None,
) -> dict[str, Any]:
    """Tạo và gửi mã OTP 6 chữ số qua email (hoặc dev_preview nếu SMTP chưa cấu hình)."""
    norm_email = validate_email(email)
    norm_purpose = (purpose or "").strip()
    if norm_purpose not in VALID_OTP_PURPOSES:
        raise AuthValidationError(
            "Mục đích OTP không hợp lệ (chỉ hỗ trợ register, reset_password, change_password, login_google, login_phone)"
        )

    now = datetime.now(timezone.utc)
    now_iso = now.isoformat()
    expires_iso = (now + timedelta(minutes=OTP_TTL_MINUTES)).isoformat()
    otp_id = str(uuid.uuid4())
    code = f"{secrets.randbelow(1_000_000):06d}"
    code_hash = _hash_otp_code(norm_email, norm_purpose, code)

    with db.connect() as conn:
        existing_user = conn.execute(
            "SELECT id FROM users_profiles WHERE email = ?",
            (norm_email,),
        ).fetchone()

        if norm_purpose == "register":
            if existing_user is not None:
                raise AuthConflictError("Email đã được đăng ký")
        elif norm_purpose in {"login_google", "login_phone"}:
            # Cho phép gửi mã Email OTP cho mọi email hợp lệ khi đăng nhập Google hoặc SĐT
            pass
        else:
            if existing_user is None or existing_user["id"] == DEFAULT_USER_ID:
                raise AuthNotFoundError("Không tìm thấy tài khoản với email này")

        if cooldown_seconds > 0:
            latest = conn.execute(
                """
                SELECT created_at FROM auth_otps
                WHERE email = ? AND purpose = ? AND used_at IS NULL
                ORDER BY created_at DESC
                LIMIT 1
                """,
                (norm_email, norm_purpose),
            ).fetchone()
            if latest is not None:
                elapsed = (now - _parse_iso_utc(latest["created_at"])).total_seconds()
                if elapsed < cooldown_seconds:
                    retry_after = max(1, math.ceil(cooldown_seconds - elapsed))
                    raise AuthRateLimitError(
                        f"Vui lòng đợi {retry_after} giây trước khi gửi lại mã OTP",
                        extra={"retryAfterSeconds": retry_after},
                    )

        # Vô hiệu hóa các mã OTP chưa dùng trước đó cùng mục đích
        conn.execute(
            """
            UPDATE auth_otps
            SET used_at = ?
            WHERE email = ? AND purpose = ? AND used_at IS NULL
            """,
            (now_iso, norm_email, norm_purpose),
        )
        conn.execute(
            """
            INSERT INTO auth_otps (
                id, email, purpose, code_hash, expires_at,
                attempts, max_attempts, used_at, created_at
            ) VALUES (?, ?, ?, ?, ?, 0, ?, NULL, ?)
            """,
            (
                otp_id,
                norm_email,
                norm_purpose,
                code_hash,
                expires_iso,
                OTP_MAX_ATTEMPTS,
                now_iso,
            ),
        )

    smtp_host = os.environ.get("SMTP_HOST", "").strip()
    smtp_user = os.environ.get("SMTP_USER", "").strip()
    smtp_from = os.environ.get("SMTP_FROM", "").strip() or smtp_user or "AgriLib <no-reply@agrolib.local>"
    allow_dev_otp = os.environ.get("AGRO_ALLOW_DEV_OTP", "1").strip() != "0"

    if email_sender is not None or (smtp_host and allow_network):
        msg = _build_otp_email_message(
            recipient=norm_email,
            code=code,
            purpose=norm_purpose,
            sender_address=smtp_from,
        )
        try:
            if email_sender is not None:
                email_sender(msg)
            else:
                _send_via_smtp(msg)
        except Exception:
            # Xóa OTP vừa tạo để người dùng không bị kẹt cooldown khi gửi SMTP lỗi
            with db.connect() as conn:
                conn.execute("DELETE FROM auth_otps WHERE id = ?", (otp_id,))
            raise
        return {
            "sent": True,
            "email": norm_email,
            "purpose": norm_purpose,
            "deliveryMode": "smtp",
            "expiresInSeconds": OTP_TTL_MINUTES * 60,
            "cooldownSeconds": cooldown_seconds,
        }

    if not allow_dev_otp:
        with db.connect() as conn:
            conn.execute("DELETE FROM auth_otps WHERE id = ?", (otp_id,))
        raise AuthServiceUnavailableError(
            "Dịch vụ gửi email OTP (SMTP) chưa được cấu hình"
        )

    return {
        "sent": True,
        "email": norm_email,
        "purpose": norm_purpose,
        "deliveryMode": "dev_preview",
        "devOtpCode": code,
        "expiresInSeconds": OTP_TTL_MINUTES * 60,
        "cooldownSeconds": cooldown_seconds,
    }


def verify_email_otp(
    db: Database,
    email: str,
    purpose: str,
    code: str,
    *,
    consume: bool = False,
) -> dict[str, Any]:
    """Xác thực mã OTP 6 chữ số, đếm số lần sai và khóa sau 5 lần thử sai."""
    norm_email = validate_email(email)
    norm_purpose = (purpose or "").strip()
    if norm_purpose not in VALID_OTP_PURPOSES:
        raise AuthValidationError("Mục đích OTP không hợp lệ")

    raw_code = str(code or "").strip()
    if not raw_code:
        raise AuthValidationError("Vui lòng nhập mã OTP")

    now = datetime.now(timezone.utc)
    now_iso = now.isoformat()
    mismatch_remaining: int | None = None

    with db.connect() as conn:
        row = conn.execute(
            """
            SELECT * FROM auth_otps
            WHERE email = ? AND purpose = ? AND used_at IS NULL
            ORDER BY created_at DESC
            LIMIT 1
            """,
            (norm_email, norm_purpose),
        ).fetchone()
        if row is None:
            raise AuthValidationError(
                "Mã OTP không tồn tại hoặc đã hết hiệu lực. Vui lòng yêu cầu mã mới."
            )

        attempts = int(row["attempts"])
        max_attempts = int(row["max_attempts"])
        if attempts >= max_attempts:
            raise AuthRateLimitError(
                "Bạn đã nhập sai mã OTP quá 5 lần. Vui lòng yêu cầu mã mới.",
                extra={"attemptsRemaining": 0},
            )

        expires_at = _parse_iso_utc(row["expires_at"])
        if now > expires_at:
            raise AuthValidationError(
                "Mã OTP đã hết hạn (quá 10 phút). Vui lòng yêu cầu mã mới."
            )

        is_valid_format = len(raw_code) == 6 and raw_code.isdigit()
        matched = is_valid_format and _verify_otp_hash(
            norm_email, norm_purpose, raw_code, row["code_hash"]
        )
        if not matched:
            new_attempts = attempts + 1
            conn.execute(
                "UPDATE auth_otps SET attempts = ? WHERE id = ?",
                (new_attempts, row["id"]),
            )
            mismatch_remaining = max(0, max_attempts - new_attempts)
        elif consume:
            updated = conn.execute(
                "UPDATE auth_otps SET used_at = ? WHERE id = ? AND used_at IS NULL",
                (now_iso, row["id"]),
            )
            if updated.rowcount != 1:
                raise AuthValidationError("Mã OTP đã được sử dụng")

    if mismatch_remaining is not None:
        if mismatch_remaining == 0:
            raise AuthRateLimitError(
                "Mã OTP không đúng. Bạn đã nhập sai 5 lần — vui lòng yêu cầu mã mới.",
                extra={"attemptsRemaining": 0},
            )
        raise AuthValidationError(
            f"Mã OTP không đúng (còn {mismatch_remaining} lần thử)",
            extra={"attemptsRemaining": mismatch_remaining},
        )

    return {
        "verified": True,
        "email": norm_email,
        "purpose": norm_purpose,
        "consumed": consume,
    }


def verify_google_id_token(
    id_token: str,
    *,
    allow_network: bool = True,
    expected_client_id: str = "",
    token_verifier: Callable[[str], dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """Xác minh Google ID Token qua tokeninfo (hoặc dev preview khi chưa cấu hình Client ID)."""
    raw_token = str(id_token or "").strip()
    if not raw_token:
        raise AuthValidationError("Thiếu Google ID token")

    client_id = (
        expected_client_id or os.environ.get("GOOGLE_CLIENT_ID", "")
    ).strip()
    allow_dev_google = os.environ.get("AGRO_ALLOW_DEV_GOOGLE", "1").strip() != "0"

    if raw_token.startswith("dev_google:"):
        if client_id or not allow_dev_google:
            raise AuthUnauthorizedError(
                "Token thử nghiệm Google không được phép khi đã cấu hình GOOGLE_CLIENT_ID"
            )
        parts = raw_token.split(":", 2)
        if len(parts) < 2:
            raise AuthValidationError("Định dạng dev_google token không hợp lệ")
        email = validate_email(parts[1])
        name = (
            parts[2].strip()
            if len(parts) >= 3 and parts[2].strip()
            else email.split("@")[0]
        )
        sub_digest = hashlib.sha256(email.encode("utf-8")).hexdigest()[:20]
        return {
            "sub": f"dev_google_{sub_digest}",
            "email": email,
            "email_verified": True,
            "name": name,
            "picture": "",
            "aud": "",
        }

    if token_verifier is not None:
        claims = token_verifier(raw_token)
    else:
        if not allow_network:
            raise AuthServiceUnavailableError(
                "Không thể xác minh Google ID token khi tắt kết nối mạng"
            )
        url = f"{GOOGLE_TOKENINFO_URL}?{urllib.parse.urlencode({'id_token': raw_token})}"
        req = urllib.request.Request(
            url, headers={"Accept": "application/json"}, method="GET"
        )
        try:
            with urllib.request.urlopen(req, timeout=8.0) as resp:
                claims = json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            raise AuthUnauthorizedError(
                "Google ID token không hợp lệ hoặc đã hết hạn"
            ) from exc
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
            raise AuthServiceUnavailableError(
                "Không kết nối được dịch vụ xác thực Google"
            ) from exc

    if not isinstance(claims, dict):
        raise AuthUnauthorizedError("Phản hồi Google tokeninfo không hợp lệ")

    raw_verified = claims.get("email_verified")
    if not (raw_verified is True or str(raw_verified).strip().lower() == "true"):
        raise AuthUnauthorizedError("Tài khoản Google chưa xác thực email")

    email = validate_email(str(claims.get("email") or ""))
    sub = str(claims.get("sub") or "").strip()
    if not sub:
        raise AuthUnauthorizedError("Thiếu định danh Google (sub)")

    if client_id:
        allowed_client_ids = {
            c.strip() for c in client_id.split(",") if c.strip()
        }
        aud = str(claims.get("aud") or "").strip()
        if aud not in allowed_client_ids:
            raise AuthUnauthorizedError("Google Client ID (aud) không khớp")

    display_name = str(claims.get("name") or "").strip() or email.split("@")[0]
    return {
        "sub": sub,
        "email": email,
        "email_verified": True,
        "name": display_name,
        "picture": str(claims.get("picture") or "").strip(),
        "aud": str(claims.get("aud") or "").strip(),
    }


def login_or_register_google(
    db: Database,
    claims: dict[str, Any],
    *,
    otp_code: str = "",
    require_otp: bool = False,
) -> dict[str, Any]:
    """Tạo mới hoặc liên kết tài khoản theo google_sub / email, kiểm tra Email OTP nếu yêu cầu và xoay vòng token."""
    sub = str(claims.get("sub") or "").strip()
    email = validate_email(str(claims.get("email") or ""))
    display_name = str(claims.get("name") or "").strip() or email.split("@")[0]
    avatar_url = str(claims.get("picture") or "").strip()
    if not sub:
        raise AuthValidationError("Thiếu định danh Google (sub)")

    clean_otp = str(otp_code or "").strip()
    if require_otp or clean_otp:
        if not clean_otp:
            raise AuthValidationError(
                "Vui lòng nhập mã OTP 6 chữ số đã gửi về email để đăng nhập Google"
            )
        verify_email_otp(db, email, "login_google", clean_otp, consume=True)

    new_token = secrets.token_hex(24)
    now = utc_now_iso()

    with db.connect() as conn:
        row = conn.execute(
            "SELECT * FROM users_profiles WHERE google_sub = ?", (sub,)
        ).fetchone()
        if row is None:
            row = conn.execute(
                "SELECT * FROM users_profiles WHERE email = ?", (email,)
            ).fetchone()

        if row is not None and row["id"] != DEFAULT_USER_ID:
            next_name = row["display_name"] or display_name
            next_avatar = avatar_url or (row["avatar_url"] or "")
            conn.execute(
                """
                UPDATE users_profiles
                SET google_sub = ?,
                    auth_provider = 'google',
                    email_verified = 1,
                    avatar_url = ?,
                    display_name = ?,
                    token = ?,
                    updated_at = ?
                WHERE id = ?
                """,
                (sub, next_avatar, next_name, new_token, now, row["id"]),
            )
            updated = conn.execute(
                "SELECT * FROM users_profiles WHERE id = ?", (row["id"],)
            ).fetchone()
            return serialize_user_session(updated, include_token=True)

        new_id = str(uuid.uuid4())
        conn.execute(
            """
            INSERT INTO users_profiles (
                id, email, password_hash, token, display_name, location_name,
                role, is_verified_expert, google_sub, auth_provider,
                email_verified, avatar_url, updated_at, created_at
            ) VALUES (?, ?, NULL, ?, ?, ?, 'farmer', 0, ?, 'google', 1, ?, ?, ?)
            """,
            (
                new_id,
                email,
                new_token,
                display_name,
                "Đà Lạt, Lâm Đồng",
                sub,
                avatar_url,
                now,
                now,
            ),
        )
        created = conn.execute(
            "SELECT * FROM users_profiles WHERE id = ?", (new_id,)
        ).fetchone()
        return serialize_user_session(created, include_token=True)


def login_or_register_facebook(
    db: Database,
    facebook_id: str,
    display_name: str,
    email: str = "",
    avatar_url: str = "",
) -> dict[str, Any]:
    """Đăng nhập hoặc tạo tài khoản Facebook trực tiếp (KHÔNG cần OTP) và xoay vòng token."""
    fb_id = str(facebook_id or "").strip()
    if not fb_id:
        raise AuthValidationError("Thiếu định danh Facebook (facebookId)")

    norm_email = validate_email(email) if (email or "").strip() else ""
    clean_name = (display_name or "").strip() or (
        norm_email.split("@")[0] if norm_email else "Nhà vườn Facebook"
    )
    clean_avatar = str(avatar_url or "").strip()
    new_token = secrets.token_hex(24)
    now = utc_now_iso()

    with db.connect() as conn:
        row = conn.execute(
            "SELECT * FROM users_profiles WHERE facebook_id = ?", (fb_id,)
        ).fetchone()
        if row is None and norm_email:
            row = conn.execute(
                "SELECT * FROM users_profiles WHERE email = ?", (norm_email,)
            ).fetchone()

        if row is not None and row["id"] != DEFAULT_USER_ID:
            next_name = row["display_name"] or clean_name
            next_avatar = clean_avatar or (row["avatar_url"] or "")
            next_email = row["email"] or (norm_email or None)
            conn.execute(
                """
                UPDATE users_profiles
                SET facebook_id = ?,
                    email = ?,
                    auth_provider = 'facebook',
                    avatar_url = ?,
                    display_name = ?,
                    token = ?,
                    updated_at = ?
                WHERE id = ?
                """,
                (fb_id, next_email, next_avatar, next_name, new_token, now, row["id"]),
            )
            updated = conn.execute(
                "SELECT * FROM users_profiles WHERE id = ?", (row["id"],)
            ).fetchone()
            return serialize_user_session(updated, include_token=True)

        new_id = str(uuid.uuid4())
        try:
            conn.execute(
                """
                INSERT INTO users_profiles (
                    id, email, facebook_id, password_hash, token, display_name,
                    location_name, role, is_verified_expert, auth_provider,
                    email_verified, avatar_url, updated_at, created_at
                ) VALUES (?, ?, ?, NULL, ?, ?, ?, 'farmer', 0, 'facebook', 0, ?, ?, ?)
                """,
                (
                    new_id,
                    norm_email or None,
                    fb_id,
                    new_token,
                    clean_name,
                    "Đà Lạt, Lâm Đồng",
                    clean_avatar,
                    now,
                    now,
                ),
            )
        except sqlite3.IntegrityError as exc:
            raise AuthConflictError("Tài khoản Facebook hoặc email đã tồn tại") from exc
        created = conn.execute(
            "SELECT * FROM users_profiles WHERE id = ?", (new_id,)
        ).fetchone()
        return serialize_user_session(created, include_token=True)


def login_or_register_phone(
    db: Database,
    phone: str,
    email: str,
    otp_code: str,
    display_name: str = "",
) -> dict[str, Any]:
    """Đăng nhập / tạo tài khoản bằng Số điện thoại VN + Email OTP ('login_phone') bắt buộc."""
    norm_phone = validate_vn_phone(phone)
    norm_email = validate_email(email)
    clean_otp = str(otp_code or "").strip()
    if not clean_otp:
        raise AuthValidationError(
            "Vui lòng nhập mã OTP 6 chữ số đã gửi về email để xác thực số điện thoại"
        )

    verify_email_otp(db, norm_email, "login_phone", clean_otp, consume=True)

    clean_name = (display_name or "").strip() or f"Nhà vườn {norm_phone[-4:]}"
    new_token = secrets.token_hex(24)
    now = utc_now_iso()

    with db.connect() as conn:
        phone_row = conn.execute(
            "SELECT * FROM users_profiles WHERE phone = ?", (norm_phone,)
        ).fetchone()
        email_row = conn.execute(
            "SELECT * FROM users_profiles WHERE email = ?", (norm_email,)
        ).fetchone()

        if (
            phone_row is not None
            and phone_row["id"] != DEFAULT_USER_ID
            and email_row is not None
            and email_row["id"] != DEFAULT_USER_ID
            and phone_row["id"] != email_row["id"]
        ):
            raise AuthConflictError(
                "Số điện thoại và email này đã thuộc về hai tài khoản khác nhau"
            )

        row = (
            phone_row
            if (phone_row is not None and phone_row["id"] != DEFAULT_USER_ID)
            else email_row
        )
        if row is not None and row["id"] != DEFAULT_USER_ID:
            next_name = (display_name or "").strip() or row["display_name"] or clean_name
            conn.execute(
                """
                UPDATE users_profiles
                SET phone = ?,
                    email = ?,
                    email_verified = 1,
                    auth_provider = 'phone',
                    display_name = ?,
                    token = ?,
                    updated_at = ?
                WHERE id = ?
                """,
                (norm_phone, norm_email, next_name, new_token, now, row["id"]),
            )
            updated = conn.execute(
                "SELECT * FROM users_profiles WHERE id = ?", (row["id"],)
            ).fetchone()
            return serialize_user_session(updated, include_token=True)

        new_id = str(uuid.uuid4())
        try:
            conn.execute(
                """
                INSERT INTO users_profiles (
                    id, email, phone, password_hash, token, display_name,
                    location_name, role, is_verified_expert, auth_provider,
                    email_verified, avatar_url, updated_at, created_at
                ) VALUES (?, ?, ?, NULL, ?, ?, ?, 'farmer', 0, 'phone', 1, '', ?, ?)
                """,
                (
                    new_id,
                    norm_email,
                    norm_phone,
                    new_token,
                    clean_name,
                    "Đà Lạt, Lâm Đồng",
                    now,
                    now,
                ),
            )
        except sqlite3.IntegrityError as exc:
            raise AuthConflictError("Số điện thoại hoặc email đã được sử dụng") from exc
        created = conn.execute(
            "SELECT * FROM users_profiles WHERE id = ?", (new_id,)
        ).fetchone()
        return serialize_user_session(created, include_token=True)


def register_with_username(
    db: Database,
    username: str,
    password: str,
    display_name: str = "",
    location_name: str = "Đà Lạt, Lâm Đồng",
) -> dict[str, Any]:
    """Đăng ký tài khoản chay bằng Tên tài khoản + Mật khẩu (>= 6 ký tự, KHÔNG cần OTP)."""
    norm_username = validate_username(username)
    if not isinstance(password, str) or len(password) < 6 or len(password) > 128:
        raise AuthValidationError(
            "Mật khẩu phải có từ 6 đến 128 ký tự"
        )
    clean_name = (display_name or "").strip() or norm_username
    clean_location = (location_name or "").strip() or "Đà Lạt, Lâm Đồng"
    new_id = str(uuid.uuid4())
    token = secrets.token_hex(24)
    now = utc_now_iso()

    try:
        with db.connect() as conn:
            exists = conn.execute(
                "SELECT 1 FROM users_profiles WHERE username = ?", (norm_username,)
            ).fetchone()
            if exists is not None:
                raise AuthConflictError("Tên tài khoản đã tồn tại")

            conn.execute(
                """
                INSERT INTO users_profiles (
                    id, email, username, password_hash, token, display_name,
                    location_name, role, is_verified_expert, auth_provider,
                    email_verified, avatar_url, updated_at, created_at
                ) VALUES (?, NULL, ?, ?, ?, ?, ?, 'farmer', 0, 'username', 0, '', ?, ?)
                """,
                (
                    new_id,
                    norm_username,
                    hash_password(password),
                    token,
                    clean_name,
                    clean_location,
                    now,
                    now,
                ),
            )
            created = conn.execute(
                "SELECT * FROM users_profiles WHERE id = ?", (new_id,)
            ).fetchone()
    except sqlite3.IntegrityError as exc:
        raise AuthConflictError("Tên tài khoản đã tồn tại") from exc

    return serialize_user_session(created, include_token=True)


def register_with_password(
    db: Database,
    *,
    email: str,
    password: str,
    display_name: str = "Người làm vườn",
    location_name: str = "Đà Lạt, Lâm Đồng",
    otp_code: str = "",
    require_otp: bool = False,
) -> dict[str, Any]:
    """Đăng ký tài khoản mới (hỗ trợ OTP bắt buộc hoặc tương thích legacy)."""
    norm_email = validate_email(email)
    clean_name = (display_name or "").strip() or "Người làm vườn"
    clean_location = (location_name or "").strip() or "Đà Lạt, Lâm Đồng"
    clean_otp = str(otp_code or "").strip()

    use_otp_flow = bool(clean_otp) or bool(require_otp)
    if use_otp_flow:
        validate_strong_password(password)
        with db.connect() as conn:
            exists = conn.execute(
                "SELECT 1 FROM users_profiles WHERE email = ?", (norm_email,)
            ).fetchone()
            if exists is not None:
                raise AuthConflictError("Email đã được đăng ký")
        if not clean_otp:
            raise AuthValidationError(
                "Vui lòng nhập mã OTP 6 chữ số đã gửi về email"
            )
        verify_email_otp(db, norm_email, "register", clean_otp, consume=True)
        email_verified = 1
    else:
        if not isinstance(password, str) or len(password) < 4:
            raise AuthValidationError(
                "Email và mật khẩu (>= 4 ký tự) là bắt buộc"
            )
        email_verified = 0

    new_id = str(uuid.uuid4())
    token = secrets.token_hex(24)
    now = utc_now_iso()

    try:
        with db.connect() as conn:
            conn.execute(
                """
                INSERT INTO users_profiles (
                    id, email, password_hash, token, display_name, location_name,
                    role, is_verified_expert, auth_provider, email_verified,
                    avatar_url, updated_at, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, 'farmer', 0, 'local', ?, '', ?, ?)
                """,
                (
                    new_id,
                    norm_email,
                    hash_password(password),
                    token,
                    clean_name,
                    clean_location,
                    email_verified,
                    now,
                    now,
                ),
            )
            created = conn.execute(
                "SELECT * FROM users_profiles WHERE id = ?", (new_id,)
            ).fetchone()
    except sqlite3.IntegrityError as exc:
        raise AuthConflictError("Email đã được đăng ký") from exc

    return serialize_user_session(created, include_token=True)


def login_with_password(
    db: Database,
    identifier: str = "",
    password: str = "",
    otp_code: str = "",
    *,
    email: str = "",
) -> dict[str, Any]:
    """Đăng nhập bằng email hoặc tên tài khoản và mật khẩu (hỗ trợ tùy chọn otpCode)."""
    raw_identifier = (identifier or email or "").strip().lower()
    clean_otp = str(otp_code or "").strip()
    if not raw_identifier:
        raise AuthUnauthorizedError("Sai tên tài khoản/email hoặc mật khẩu")

    with db.connect() as conn:
        if "@" in raw_identifier:
            user = conn.execute(
                "SELECT * FROM users_profiles WHERE email = ?", (raw_identifier,)
            ).fetchone()
        else:
            user = conn.execute(
                "SELECT * FROM users_profiles WHERE username = ? OR email = ?",
                (raw_identifier, raw_identifier),
            ).fetchone()
        if (
            user is None
            or user["id"] == DEFAULT_USER_ID
            or not verify_password(password or "", user["password_hash"])
        ):
            raise AuthUnauthorizedError("Sai tên tài khoản/email hoặc mật khẩu")

        if clean_otp:
            if not user["email"]:
                raise AuthValidationError(
                    "Tài khoản chưa liên kết email để xác thực OTP"
                )
            verify_email_otp(db, user["email"], "login", clean_otp, consume=True)
            conn.execute(
                "UPDATE users_profiles SET email_verified = 1, updated_at = ? WHERE id = ?",
                (utc_now_iso(), user["id"]),
            )
            user = conn.execute(
                "SELECT * FROM users_profiles WHERE id = ?", (user["id"],)
            ).fetchone()
        elif not user["token"]:
            new_token = secrets.token_hex(24)
            conn.execute(
                "UPDATE users_profiles SET token = ?, updated_at = ? WHERE id = ?",
                (new_token, utc_now_iso(), user["id"]),
            )
            user = conn.execute(
                "SELECT * FROM users_profiles WHERE id = ?", (user["id"],)
            ).fetchone()

    return serialize_user_session(user, include_token=True)


def change_password(
    db: Database,
    user_id: str,
    current_password: str,
    new_password: str,
    otp_code: str,
) -> dict[str, Any]:
    """Đổi mật khẩu tài khoản đang đăng nhập kèm xác thực OTP và xoay vòng token."""
    if not user_id or user_id == DEFAULT_USER_ID:
        raise AuthUnauthorizedError("Yêu cầu đăng nhập để đổi mật khẩu")

    with db.connect() as conn:
        user = conn.execute(
            "SELECT * FROM users_profiles WHERE id = ?", (user_id,)
        ).fetchone()
    if user is None:
        raise AuthUnauthorizedError("Phiên đăng nhập không hợp lệ")

    if user["password_hash"]:
        if not verify_password(current_password or "", user["password_hash"]):
            raise AuthUnauthorizedError("Mật khẩu hiện tại không đúng")

    validate_strong_password(new_password)
    if not user["email"]:
        raise AuthValidationError("Tài khoản chưa có email để xác thực OTP")

    verify_email_otp(
        db, user["email"], "change_password", otp_code, consume=True
    )

    new_token = secrets.token_hex(24)
    now = utc_now_iso()
    with db.connect() as conn:
        conn.execute(
            """
            UPDATE users_profiles
            SET password_hash = ?,
                token = ?,
                email_verified = 1,
                updated_at = ?
            WHERE id = ?
            """,
            (hash_password(new_password), new_token, now, user_id),
        )
        updated = conn.execute(
            "SELECT * FROM users_profiles WHERE id = ?", (user_id,)
        ).fetchone()

    return serialize_user_session(updated, include_token=True)


def reset_password_with_otp(
    db: Database,
    email: str,
    otp_code: str,
    new_password: str,
) -> dict[str, Any]:
    """Đặt lại mật khẩu khi quên bằng mã OTP gửi về email và xoay vòng token."""
    norm_email = validate_email(email)
    validate_strong_password(new_password)

    with db.connect() as conn:
        user = conn.execute(
            "SELECT * FROM users_profiles WHERE email = ?", (norm_email,)
        ).fetchone()
    if user is None or user["id"] == DEFAULT_USER_ID:
        raise AuthNotFoundError("Không tìm thấy tài khoản với email này")

    verify_email_otp(db, norm_email, "reset_password", otp_code, consume=True)

    new_token = secrets.token_hex(24)
    now = utc_now_iso()
    with db.connect() as conn:
        conn.execute(
            """
            UPDATE users_profiles
            SET password_hash = ?,
                token = ?,
                email_verified = 1,
                updated_at = ?
            WHERE id = ?
            """,
            (hash_password(new_password), new_token, now, user["id"]),
        )
        updated = conn.execute(
            "SELECT * FROM users_profiles WHERE id = ?", (user["id"],)
        ).fetchone()

    return serialize_user_session(updated, include_token=True)


def get_authenticated_user(db: Database, user_id: str) -> dict[str, Any]:
    if not user_id or user_id == DEFAULT_USER_ID:
        raise AuthUnauthorizedError("Yêu cầu đăng nhập tài khoản")
    with db.connect() as conn:
        user = conn.execute(
            "SELECT * FROM users_profiles WHERE id = ?", (user_id,)
        ).fetchone()
    if user is None:
        raise AuthUnauthorizedError("Phiên đăng nhập không tồn tại")
    return serialize_user_session(user, include_token=False)


def logout_user(db: Database, user_id: str) -> dict[str, Any]:
    if not user_id or user_id == DEFAULT_USER_ID:
        raise AuthUnauthorizedError("Yêu cầu đăng nhập để đăng xuất")
    rotated = secrets.token_hex(24)
    now = utc_now_iso()
    with db.connect() as conn:
        res = conn.execute(
            "UPDATE users_profiles SET token = ?, updated_at = ? WHERE id = ?",
            (rotated, now, user_id),
        )
        if res.rowcount != 1:
            raise AuthUnauthorizedError("Phiên đăng nhập không tồn tại")
    return {"status": "logged_out"}
