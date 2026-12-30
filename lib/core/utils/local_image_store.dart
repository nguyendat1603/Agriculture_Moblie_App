import 'dart:typed_data';

import 'local_image_store_stub.dart'
    if (dart.library.io) 'local_image_store_io.dart' as impl;

/// Tiền tố đánh dấu đường dẫn ảnh cộng đồng đã được lưu ra tệp cục bộ
/// thay vì nhét chuỗi base64 nặng vào SharedPreferences.
const String kLocalImageRefPrefix = 'local_img://';

/// Kiểm tra xem chuỗi ảnh có phải là tham chiếu tệp cục bộ không.
bool isLocalImageRef(String value) => value.startsWith(kLocalImageRefPrefix);

/// Lưu chuỗi base64 ảnh ra tệp cục bộ (trên Android/iOS/Desktop) và trả về
/// tham chiếu gọn `local_img://...`. Trên Web hoặc khi không ghi được tệp,
/// tự động giữ nguyên chuỗi ban đầu để đảm bảo tương thích.
Future<String> persistImageBase64ToLocalFile(String imageOrRef) {
  return impl.persistImageBase64ToLocalFile(imageOrRef);
}

/// Đọc lại chuỗi base64 từ tham chiếu tệp cục bộ (dùng khi gửi lên Backend).
Future<String?> resolveImageRefToBase64(String imageOrRef) {
  return impl.resolveImageRefToBase64(imageOrRef);
}

/// Giải mã đồng bộ ra bytes ảnh từ cả tệp cục bộ (`local_img://...`) lẫn chuỗi base64.
Uint8List? readImageRefBytesSync(String imageOrRef) {
  return impl.readImageRefBytesSync(imageOrRef);
}
