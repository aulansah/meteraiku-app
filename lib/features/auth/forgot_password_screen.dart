import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import 'auth_repository.dart';

/// SCR-006/007 (Lupa & Atur Ulang Password) — FR-006.
/// Langkah 1: minta kode ke nomor telepon. Langkah 2: kode + password baru.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _auth = AuthRepository();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _loading = false;
  String? _error;
  String? _devCode;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendCode() => _run(() async {
        final dev = await _auth.forgotPassword(_phone.text.trim());
        if (!mounted) return;
        setState(() {
          _codeSent = true;
          _devCode = dev;
        });
      });

  Future<void> _reset() => _run(() async {
        if (_password.text.length < 8) {
          setState(() => _error = 'Password minimal 8 karakter');
          return;
        }
        await _auth.resetPassword(phoneNumber: _phone.text.trim(), code: _code.text.trim(), newPassword: _password.text);
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Password berhasil diubah. Silakan masuk.')));
        Navigator.of(context).pop();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa Password'), backgroundColor: AppColors.background, elevation: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _codeSent
                    ? 'Jika nomor terdaftar, kode 6 digit sudah dikirim. Masukkan kode dan password baru.'
                    : 'Masukkan nomor telepon akun Anda. Kami akan mengirim kode untuk mengatur ulang password.',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _phone,
                enabled: !_codeSent,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Nomor Telepon'),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: 'Kode OTP', counterText: ''),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password Baru', helperText: 'Minimal 8 karakter'),
                ),
                if (_devCode != null) ...[
                  const SizedBox(height: 10),
                  Text('[DEV] Kode: $_devCode',
                      style: const TextStyle(fontSize: 11, color: AppColors.warning, fontWeight: FontWeight.w700)),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loading ? null : (_codeSent ? _reset : _sendCode),
                child: _loading
                    ? const SizedBox(
                        width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(_codeSent ? 'Simpan Password Baru' : 'Kirim Kode'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
