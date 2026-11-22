import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../document/upload_screen.dart';
import '../notification/notifications_screen.dart';
import '../payment/purchase_screen.dart';

/// Implementasi nyata SCR-010 (Home Dashboard) — mengambil saldo
/// sungguhan dari GET /api/v1/wallet/balance (Phase 7.6), bukan
/// data statis seperti di mockup HTML Phase 4C.
///
/// [embedded]=true berarti dipakai di dalam RootShell (tanpa Scaffold
/// sendiri, karena Scaffold+BottomNav sudah disediakan RootShell).
class HomeScreen extends StatefulWidget {
  final bool embedded;
  const HomeScreen({super.key, this.embedded = false});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = ApiClient();
  bool _loading = true;
  String? _error;
  int _balance = 0; // jumlah e-Meterai tersedia (bukan Rupiah)
  int _reserved = 0; // sedang diproses

  @override
  void initState() {
    super.initState();
    _loadBalance();
  }

  Future<void> _loadBalance() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.get('/wallet/balance') as Map<String, dynamic>;
      setState(() {
        _balance = data['balance'] as int;
        _reserved = (data['reserved_balance'] as int?) ?? 0;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Gagal memuat saldo. Periksa koneksi Anda.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = RefreshIndicator(
      onRefresh: _loadBalance,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Selamat siang 👋',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              IconButton(
                icon: const Icon(Icons.notifications_none, color: AppColors.textPrimary),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Notifikasi'), backgroundColor: AppColors.background, elevation: 0),
                      body: const NotificationsScreen(),
                    )),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          _buildBalanceCard(),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const UploadDocumentScreen()),
              );
              _loadBalance(); // saldo berubah setelah pembubuhan
            },
            child: const Text('Stempel Dokumen'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PurchaseScreen()),
              );
              _loadBalance(); // refresh saldo setelah kembali dari alur pembelian
            },
            child: const Text('Beli e-Meterai'),
          ),
        ],
      ),
    );

    // Kalau embedded (dalam RootShell), Scaffold+SafeArea sudah disediakan
    // parent — jangan dibungkus dua kali.
    if (widget.embedded) return content;
    return Scaffold(body: SafeArea(child: content));
  }

  Widget _buildBalanceCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _error != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_error!, style: const TextStyle(color: Colors.white)),
                    TextButton(
                      onPressed: _loadBalance,
                      child: const Text('Coba Lagi', style: TextStyle(color: AppColors.secondary)),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('SALDO E-METERAI',
                        style: TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text('$_balance e-Meterai',
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(_reserved > 0 ? '$_reserved sedang diproses' : 'Siap dibubuhkan',
                        style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ],
                ),
    );
  }

}
