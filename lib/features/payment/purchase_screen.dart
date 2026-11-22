import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'payment_repository.dart';
import 'payment_screen.dart';

/// Implementasi nyata SCR-012 (Purchase). Idempotency key dibuat SEKALI
/// saat layar ini dibuka (bukan tiap tap Lanjutkan) — sesuai catatan di
/// PaymentRepository.
class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({super.key});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  int _quantity = 5;
  bool _loading = false;
  String? _error;
  final _repo = PaymentRepository();
  late final String _idempotencyKey;

  static const unitPrice = 10000;
  static const serviceFee = 2000;

  @override
  void initState() {
    super.initState();
    _idempotencyKey = _repo.generateIdempotencyKey();
  }

  int get _total => _quantity * unitPrice + serviceFee;

  Future<void> _handleContinue() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order = await _repo.createOrder(quantity: _quantity, idempotencyKey: _idempotencyKey);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PaymentScreen(orderId: order['id'] as String, totalAmount: order['total_amount'] as int)),
      );
    } catch (e) {
      setState(() => _error = 'Gagal membuat pesanan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Beli e-Meterai'), backgroundColor: AppColors.background, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text('$_quantity', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _quantity++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  _priceRow('Harga per unit', unitPrice),
                  _priceRow('Subtotal ($_quantity×)', _quantity * unitPrice),
                  _priceRow('Biaya Layanan', serviceFee),
                  const Divider(),
                  _priceRow('Total', _total, bold: true),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
            ],
            const Spacer(),
            ElevatedButton(
              onPressed: _loading ? null : _handleContinue,
              child: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Lanjutkan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priceRow(String label, int amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: bold ? 15 : 13, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: bold ? AppColors.textPrimary : AppColors.textSecondary)),
          Text('Rp ${_formatCurrency(amount)}', style: TextStyle(fontSize: bold ? 15 : 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: bold ? AppColors.primary : AppColors.textPrimary)),
        ],
      ),
    );
  }

  String _formatCurrency(int amount) => amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
}
