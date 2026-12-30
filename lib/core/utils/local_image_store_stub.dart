import 'dart:convert';
import 'dart:typed_data';

import 'local_image_store.dart';

Future<String> persistImageBase64ToLocalFile(String imageOrRef) async {
  return imageOrRef.trim();
}

Future<String?> resolveImageRefToBase64(String imageOrRef) async {
  final trimmed = imageOrRef.trim();
  if (trimmed.isEmpty || isLocalImageRef(trimmed)) return null;
  return trimmed;
}

Uint8List? readImageRefBytesSync(String imageOrRef) {
  final trimmed = imageOrRef.trim();
  if (trimmed.isEmpty || isLocalImageRef(trimmed)) return null;
  try {
    return base64Decode(trimmed);
  } catch (_) {
    return null;
  }
}
