import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'local_image_store.dart';

Directory? _cachedImageDir;

Future<Directory> _resolveImageDirectory() async {
  final cached = _cachedImageDir;
  if (cached != null && await cached.exists()) {
    return cached;
  }

  Directory candidate;
  if (Platform.isAndroid) {
    // Trên Android, systemTemp là `<appData>/cache`; dùng `<appData>/files/mam_xanh_community_images`
    // để ảnh bền vững qua các lần khởi động lại app và không bị hệ điều hành xóa khi dọn cache.
    final filesDir = Directory(
      '${Directory.systemTemp.parent.path}${Platform.pathSeparator}files${Platform.pathSeparator}mam_xanh_community_images',
    );
    try {
      await filesDir.create(recursive: true);
      candidate = filesDir;
    } catch (_) {
      candidate = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}mam_xanh_community_images',
      );
      await candidate.create(recursive: true);
    }
  } else {
    candidate = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}mam_xanh_community_images',
    );
    await candidate.create(recursive: true);
  }

  _cachedImageDir = candidate;
  return candidate;
}

String _fingerprintBytes(Uint8List bytes) {
  // FNV-1a 64-bit gọn nhẹ không cần gói ngoài, tránh tạo file trùng lặp.
  int hash = 0xcbf29ce484222325;
  const int prime = 0x100000001b3;
  for (int i = 0; i < bytes.length; i++) {
    hash ^= bytes[i];
    hash = (hash * prime) & 0x7fffffffffffffff;
  }
  return '${hash.toRadixString(16)}_${bytes.length}';
}

Future<String> persistImageBase64ToLocalFile(String imageOrRef) async {
  final trimmed = imageOrRef.trim();
  if (trimmed.isEmpty || isLocalImageRef(trimmed)) {
    return trimmed;
  }
  try {
    final bytes = base64Decode(trimmed);
    if (bytes.isEmpty) return trimmed;
    final dir = await _resolveImageDirectory();
    final filename = 'img_${_fingerprintBytes(bytes)}.jpg';
    final file = File('${dir.path}${Platform.pathSeparator}$filename');
    if (!await file.exists()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return '$kLocalImageRefPrefix${file.path}';
  } catch (_) {
    return trimmed;
  }
}

Future<String?> resolveImageRefToBase64(String imageOrRef) async {
  final trimmed = imageOrRef.trim();
  if (trimmed.isEmpty) return null;
  if (!isLocalImageRef(trimmed)) return trimmed;
  try {
    final path = trimmed.substring(kLocalImageRefPrefix.length);
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return base64Encode(bytes);
  } catch (_) {
    return null;
  }
}

Uint8List? readImageRefBytesSync(String imageOrRef) {
  final trimmed = imageOrRef.trim();
  if (trimmed.isEmpty) return null;
  try {
    if (isLocalImageRef(trimmed)) {
      final path = trimmed.substring(kLocalImageRefPrefix.length);
      final file = File(path);
      if (!file.existsSync()) return null;
      final bytes = file.readAsBytesSync();
      return bytes.isEmpty ? null : bytes;
    }
    return base64Decode(trimmed);
  } catch (_) {
    return null;
  }
}
