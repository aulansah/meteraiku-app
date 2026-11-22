import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../auth/auth_repository.dart';
import '../auth/login_screen.dart';

/// SCR-008 (Akun) — data dari GET /me; Keluar mencabut sesi di server.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _auth = AuthRepository();
  Map<String, dynamic>? _me;
  String? _error;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await _auth.me();
      if (mounted) {
        setState(() {
          _me = me;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    await _auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
  }

  String _maskPhone(String phone) {
    if (phone.length < 7) return phone;
    return '${phone.substring(0, 4)}••••${phone.substring(phone.length - 3)}';
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final verified = me?['status'] == 'verified';
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Akun', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          Row(
            children: [
              const CircleAvatar(
                  radius: 28, backgroundColor: AppColors.primaryTint, child: Icon(Icons.person, color: AppColors.primary)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(me == null ? (_error ?? 'Memuat…') : _maskPhone(me['phone_number'] as String),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    if (me != null)
                      Text(verified ? '✓ Identitas terverifikasi' : 'Identitas belum terverifikasi',
                          style: TextStyle(
                              fontSize: 11.5,
                              color: verified ? AppColors.success : AppColors.warning,
                              fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _info(Icons.lock_outline, 'PIN transaksi', me == null ? '—' : (me['pin_set'] == true ? 'Aktif' : 'Belum diatur')),
          _info(Icons.info_outline, 'Versi aplikasi', '0.2.0'),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.logout, color: AppColors.error),
            title: const Text('Keluar', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600)),
            enabled: !_loggingOut,
            onTap: _logout,
          ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
          color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: Icon(icon, color: AppColors.textPrimary, size: 20),
        title: Text(label, style: const TextStyle(fontSize: 13.5)),
        trailing: Text(value, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
      ),
    );
  }
}
