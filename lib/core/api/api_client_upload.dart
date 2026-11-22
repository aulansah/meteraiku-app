import 'dart:typed_data';

import 'api_client.dart';

/// Unggah satu berkas (multipart/form-data), dengan refresh token otomatis.
extension ApiClientUpload on ApiClient {
  Future<Map<String, dynamic>> uploadFile(
    String path, {
    required String fieldName,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final data = await multipart(path, [UploadPart(field: fieldName, fileName: fileName, bytes: bytes)]);
    return data as Map<String, dynamic>;
  }
}
