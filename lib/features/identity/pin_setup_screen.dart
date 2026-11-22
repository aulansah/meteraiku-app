import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/navigation/root_shell.dart';

/// Implementasi nyata dari langkah setup PIN (FR-007) — dipanggil setelah
/// identitas terverifikasi (BR-003), sebelum pengguna bisa bertransaksi.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key});

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  final _api = ApiClient();
  String _pin = '';
  bool _loading = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _api.post('/auth/pin/setup', body: {'pin': _pin});
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const RootShell()),
        (route) => false,
      );
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _pin = '';
      });
    } catch (_) {
      setState(() {
        _error = 'Gagal menyimpan PIN. Coba lagi.';
        _pin = '';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onDigit(String digit) {
    if (_pin.length >= 6 || _loading) return;
    setState(() => _pin += digit);
    if (_pin.length == 6) _submit();
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            children: [
              const Icon(Icons.lock_outline, size: 48, color: AppColors.primary),
              const SizedBox(height: 16),
              const Text('Buat PIN Transaksi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('PIN 6 digit ini akan digunakan setiap kali\nAnda membubuhkan e-Meterai.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(6, (i) => _dot(i < _pin.length)),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
              ],
              const Spacer(),
              if (_loading)
                const CircularProgressIndicator()
              else
                _numpad(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(bool filled) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      width: 16, height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? AppColors.primary : Colors.transparent,
        border: Border.all(color: AppColors.primary, width: 2),
      ),
    );
  }

  Widget _numpad() {
    final keys = ['1','2','3','4','5','6','7','8','9','','0','⌫'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.4,
      children: keys.map((k) {
        if (k.isEmpty) return const SizedBox();
        return TextButton(
          onPressed: () => k == '⌫' ? _onBackspace() : _onDigit(k),
          child: Text(k, style: const TextStyle(fontSize: 22, color: AppColors.textPrimary)),
        );
      }).toList(),
    );
  }
}
