import 'dart:typed_data';

import '../../core/api/api_client.dart';

class IdentityRepository {
  final ApiClient _api = ApiClient();

  Future<Map<String, dynamic>> submit({required Uint8List ktpBytes, required Uint8List selfieBytes}) async {
    final data = await _api.multipart('/identity/verify', [
      UploadPart(field: 'ktp_image', fileName: 'ktp.jpg', bytes: ktpBytes),
      UploadPart(field: 'selfie_image', fileName: 'selfie.jpg', bytes: selfieBytes),
    ]);
    return data as Map<String, dynamic>;
  }

  Future<String> getStatus() async {
    final data = await _api.get('/identity/status') as Map<String, dynamic>;
    return data['status'] as String;
  }
}
