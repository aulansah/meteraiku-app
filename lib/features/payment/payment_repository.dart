import 'dart:math';
import '../../core/api/api_client.dart';

class PaymentRepository {
  final ApiClient _api = ApiClient();

  /// Idempotency key digenerate sekali per intent pembelian (bukan
  /// per tap tombol) — kalau request gagal karena timeout dan user
  /// menekan lagi, key yang sama harus dipakai agar tidak dobel order.
  String generateIdempotencyKey() {
    final rand = Random();
    return 'order-${DateTime.now().millisecondsSinceEpoch}-${rand.nextInt(99999)}';
  }

  Future<Map<String, dynamic>> createOrder({required int quantity, required String idempotencyKey}) async {
    final data = await _api.post('/orders', body: {'quantity': quantity}, idempotencyKey: idempotencyKey);
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> pay({required String orderId, required String paymentMethod}) async {
    final data = await _api.post('/orders/$orderId/pay', body: {'payment_method': paymentMethod});
    return data as Map<String, dynamic>;
  }

  /// Hanya tersedia bila backend berjalan dengan ENVIRONMENT=local.
  Future<void> devSimulate({required String orderId, required String result}) async {
    await _api.post('/orders/$orderId/dev-simulate-payment', body: {'result': result});
  }

  Future<String> getStatus(String orderId) async {
    final data = await _api.get('/orders/$orderId/status') as Map<String, dynamic>;
    return data['status'] as String;
  }
}
