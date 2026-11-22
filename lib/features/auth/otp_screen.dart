import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/navigation/auth_gate.dart';
import 'auth_repository.dart';

/// Implementasi nyata SCR-005 (OTP). Menggantikan alur lama yang langsung
/// lompat dari Register ke Identity Verification tanpa verifikasi nomor
/// telepon — sekarang OTP benar-benar wajib (FR-004).
class OtpScreen extends StatefulWidget {
  final String phoneNumber;
  final String? devOtpCode; // hanya untuk kickoff/testing, lihat catatan backend
  const OtpScreen({super.key, required this.phoneNumber, this.devOtpCode});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _auth = AuthRepository();
  String? _devCode;
  String _code = '';
  bool _loading = false;
  String? _error;

  Future<void> _verify() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _auth.verifyOtp(phoneNumber: widget.phoneNumber, code: _code);
      if (!mounted) return;
      goToAuthGate(context); // lanjut ke langkah berikutnya sesuai status akun
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _code = '';
      });
    } catch (_) {
      setState(() {
        _error = 'Gagal memverifikasi kode. Coba lagi.';
        _code = '';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    try {
      final dev = await _auth.resendOtp(widget.phoneNumber);
      if (!mounted) return;
      setState(() {
        _devCode = dev ?? _devCode;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kode baru telah dikirim')));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _onDigit(String digit) {
    if (_code.length >= 6) return;
    setState(() => _code += digit);
    if (_code.length == 6) _verify();
  }

  void _onBackspace() {
    if (_code.isEmpty) return;
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: AppColors.background, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            const Icon(Icons.mail_outline, size: 48, color: AppColors.primary),
            const SizedBox(height: 16),
            const Text('Verifikasi Kode', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text('Kami mengirim kode 6 digit ke\n${widget.phoneNumber}',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            if ((_devCode ?? widget.devOtpCode) != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: AppColors.warningTint, borderRadius: BorderRadius.circular(8)),
                child: Text('[DEV] Kode: ${_devCode ?? widget.devOtpCode}', style: const TextStyle(fontSize: 11, color: AppColors.warning, fontWeight: FontWeight.w700)),
              ),
            ],
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(6, (i) => _digitBox(i))),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            TextButton(onPressed: _resend, child: const Text('Kirim Ulang Kode')),
            const Spacer(),
            if (_loading) const CircularProgressIndicator() else _numpad(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _digitBox(int index) {
    final filled = index < _code.length;
    return Container(
      width: 40, height: 48,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: filled ? AppColors.primaryTint : Colors.white,
        border: Border.all(color: filled ? AppColors.primary : AppColors.border, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(filled ? _code[index] : '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
    );
  }

  Widget _numpad() {
    final keys = ['1','2','3','4','5','6','7','8','9','','0','⌫'];
    return GridView.count(
      crossAxisCount: 3, shrinkWrap: true, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.6,
      children: keys.map((k) {
        if (k.isEmpty) return const SizedBox();
        return TextButton(
          onPressed: () => k == '⌫' ? _onBackspace() : _onDigit(k),
          child: Text(k, style: const TextStyle(fontSize: 20)),
        );
      }).toList(),
    );
  }
}
