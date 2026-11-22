import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/api/api_client_upload.dart';

class DocumentRepository {
  final ApiClient _api = ApiClient();

  Future<Map<String, dynamic>> upload({required String fileName, required Uint8List bytes}) {
    return _api.uploadFile('/documents', fieldName: 'file', fileName: fileName, bytes: bytes);
  }

  Future<List<dynamic>> list({String? status}) async {
    final query = status != null ? '?status=$status' : '';
    final data = await _api.get('/documents$query');
    return data as List<dynamic>? ?? [];
  }

  Future<Map<String, dynamic>> get(String id) async => (await _api.get('/documents/$id')) as Map<String, dynamic>;

  /// Status permintaan stempel terakhir; null jika belum pernah dibubuhi.
  Future<Map<String, dynamic>?> stampStatus(String id) async {
    try {
      return (await _api.get('/documents/$id/stamp-status')) as Map<String, dynamic>;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// PDF bertanda (hasil pembubuhan).
  Future<Uint8List> downloadStamped(String id) => _api.getBytes('/documents/$id/file?variant=stamped');
}
