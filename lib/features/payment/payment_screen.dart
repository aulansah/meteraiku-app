import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import 'payment_repository.dart';

/// Implementasi nyata SCR-014/015/016/017 digabung jadi satu flow —
/// memicu pembayaran (mock provider), lalu polling status setiap 3
/// detik sampai final (Phase 6.18/6.21 fallback polling).
class PaymentScreen extends StatefulWidget {
  final String orderId;
  final int totalAmount;
  const PaymentScreen({super.key, required this.orderId, required this.totalAmount});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _repo = PaymentRepository();
  String _status = 'idle'; // idle | pending | success | failed
  String? _paymentInstruction;
  String? _errorMessage;
  Timer? _pollTimer;

  Future<void> _startPayment(String method) async {
    setState(() => _status = 'processing');
    try {
      final result = await _repo.pay(orderId: widget.orderId, paymentMethod: method);
      setState(() {
        _status = 'pending';
        _paymentInstruction = result['payment_instruction'] as String?;
      });
      _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _checkStatus());
    } on ApiException catch (e) {
      setState(() {
        _status = 'failed';
        _errorMessage = e.message;
      });
    }
  }

  /// Hanya build debug + backend ENVIRONMENT=local: meniru konfirmasi dari
  /// penyedia pembayaran, karena Payment Gateway belum dipilih.
  Future<void> _devSimulate(String result) async {
    try {
      await _repo.devSimulate(orderId: widget.orderId, result: result);
      await _checkStatus();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _checkStatus() async {
    try {
      final status = await _repo.getStatus(widget.orderId);
      if (status == 'success' || status == 'failed' || status == 'expired') {
        _pollTimer?.cancel();
        if (mounted) setState(() => _status = status);
      }
    } catch (_) {
      // biarkan polling lanjut, jaringan mungkin sementara terganggu
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran'), backgroundColor: AppColors.background, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case 'idle':
        return _methodSelector();
      case 'processing':
        return const Center(child: CircularProgressIndicator());
      case 'pending':
        return _pendingView();
      case 'success':
        return _resultView(success: true);
      case 'failed':
      case 'expired':
        return _resultView(success: false);
      default:
        return const SizedBox();
    }
  }

  Widget _methodSelector() {
    return Column(
      children: [
        Text('Total: Rp ${_formatCurrency(widget.totalAmount)}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primary)),
        const SizedBox(height: 24),
        _methodTile('Virtual Account', 'virtual_account'),
        _methodTile('QRIS', 'qris'),
      ],
    );
  }

  Widget _methodTile(String label, String method) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(label),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _startPayment(method),
      ),
    );
  }

  Widget _pendingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.hourglass_top, size: 48, color: AppColors.warning),
          const SizedBox(height: 12),
          const Text('Menunggu Pembayaran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (_paymentInstruction != null)
            Text('Kode: $_paymentInstruction', style: const TextStyle(fontFamily: 'monospace', fontSize: 14)),
          const SizedBox(height: 16),
          const Text('Status dicek otomatis tiap beberapa detik...',
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          if (kDebugMode) ...[
            const SizedBox(height: 24),
            const Text('[DEV] Belum ada Payment Gateway',
                style: TextStyle(fontSize: 11, color: AppColors.warning, fontWeight: FontWeight.w700)),
            OutlinedButton(onPressed: () => _devSimulate('success'), child: const Text('Simulasikan pembayaran berhasil')),
            TextButton(onPressed: () => _devSimulate('failed'), child: const Text('Simulasikan pembayaran gagal')),
          ],
        ],
      ),
    );
  }

  Widget _resultView({required bool success}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(success ? Icons.check_circle : Icons.cancel, size: 56, color: success ? AppColors.success : AppColors.error),
          const SizedBox(height: 12),
          Text(success ? 'Pembayaran Berhasil' : (_status == 'expired' ? 'Pembayaran Kedaluwarsa' : 'Pembayaran Tidak Berhasil'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          if (!success && _errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ],
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            child: const Text('Kembali ke Beranda'),
          ),
        ],
      ),
    );
  }

  String _formatCurrency(int amount) => amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
}
