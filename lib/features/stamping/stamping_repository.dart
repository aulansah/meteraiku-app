import 'dart:math';
import '../../core/api/api_client.dart';

class StampingRepository {
  final ApiClient _api = ApiClient();

  String generateIdempotencyKey() {
    final rand = Random();
    return 'stamp-${DateTime.now().millisecondsSinceEpoch}-${rand.nextInt(99999)}';
  }

  Future<Map<String, dynamic>> setPosition({
    required String documentId,
    required int pageNumber,
    required double x, required double y, required double width, required double height,
  }) async {
    final data = await _api.post('/documents/$documentId/stamp-position', body: {
      'page_number': pageNumber, 'x': x, 'y': y, 'width': width, 'height': height,
    });
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> executeStamp({
    required String documentId, required String stampPositionId, required String pin, required String idempotencyKey,
  }) async {
    final data = await _api.post(
      '/documents/$documentId/stamp',
      body: {'stamp_position_id': stampPositionId, 'pin': pin},
      idempotencyKey: idempotencyKey,
    );
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getStampStatus(String documentId) async {
    final data = await _api.get('/documents/$documentId/stamp-status');
    return data as Map<String, dynamic>;
  }
}
