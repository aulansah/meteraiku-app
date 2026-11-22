import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';

/// Implementasi nyata SCR-033 (Transaction History) — memakai endpoint
/// GET /wallet/history yang sudah ada sejak modul wallet (Phase 8 sesi 1).
class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  State<TransactionHistoryScreen> createState() => _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  final _api = ApiClient();
  List<dynamic> _transactions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await _api.get('/wallet/history');
      setState(() => _transactions = data as List<dynamic>? ?? []);
    } catch (_) {
      setState(() => _transactions = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Text('Transaksi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _transactions.isEmpty
                    ? const Center(child: Text('Belum ada transaksi', style: TextStyle(color: AppColors.textSecondary)))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _transactions.length,
                        itemBuilder: (context, i) {
                          final t = _transactions[i] as Map<String, dynamic>;
                          return _txItem(t);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _txItem(Map<String, dynamic> t) {
    final amount = t['amount'] as int;
    final isPositive = amount > 0;
    final typeLabel = {
      'purchase': 'Pembelian e-Meterai',
      'reserve': 'Pembubuhan dokumen',
      'finalize': 'Pembubuhan e-Meterai',
      'release': 'Pengembalian (pembubuhan gagal)',
    }[t['type']] ?? t['type'];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(typeLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(t['created_at'].toString().substring(0, 16), style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Text(
            '${isPositive ? '+' : ''}$amount',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: isPositive ? AppColors.success : AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}
