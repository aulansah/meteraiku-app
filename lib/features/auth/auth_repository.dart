import '../../core/api/api_client.dart';
import '../../core/storage/token_storage.dart';

class AuthRepository {
  final ApiClient _api = ApiClient();

  Future<void> login({required String phoneNumber, required String password}) async {
    final data = await _api.post('/auth/login', body: {'phone_number': phoneNumber, 'password': password});
    await TokenStorage.saveTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
    );
  }

  /// Mengembalikan kode OTP HANYA jika backend berjalan di mode local
  /// (belum ada SMS gateway); di lingkungan lain nilainya null.
  Future<String?> register({required String phoneNumber, required String password}) async {
    final data = await _api.post('/auth/register', body: {'phone_number': phoneNumber, 'password': password});
    return data['dev_otp_code'] as String?;
  }

  Future<void> verifyOtp({required String phoneNumber, required String code}) async {
    await _api.post('/auth/otp/verify', body: {'phone_number': phoneNumber, 'otp_code': code});
  }

  Future<String?> resendOtp(String phoneNumber) async {
    final data = await _api.post('/auth/otp/send', body: {'phone_number': phoneNumber, 'purpose': 'register'});
    return data['dev_otp_code'] as String?;
  }

  Future<Map<String, dynamic>> me() async => (await _api.get('/me')) as Map<String, dynamic>;

  Future<String?> forgotPassword(String phoneNumber) async {
    final data = await _api.post('/auth/password/forgot', body: {'phone_number': phoneNumber});
    return data['dev_otp_code'] as String?;
  }

  Future<void> resetPassword({required String phoneNumber, required String code, required String newPassword}) async {
    await _api.post('/auth/password/reset',
        body: {'phone_number': phoneNumber, 'otp_code': code, 'new_password': newPassword});
  }

  /// Mencabut sesi di server (best-effort) lalu menghapus token lokal.
  Future<void> logout() async {
    final refreshToken = await TokenStorage.getRefreshToken();
    try {
      if (refreshToken != null) await _api.post('/auth/logout', body: {'refresh_token': refreshToken});
    } on ApiException {
      // tetap keluar secara lokal walau server tidak terjangkau
    }
    await TokenStorage.clear();
  }
}
