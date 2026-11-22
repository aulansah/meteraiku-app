import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../storage/token_storage.dart';
import '../theme/app_colors.dart';
import '../../features/auth/auth_repository.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/identity/identity_verification_screen.dart';
import '../../features/identity/pin_setup_screen.dart';
import 'root_shell.dart';

/// Kunci navigator global — dipakai saat sesi berakhir di tengah jalan.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Mengganti seluruh tumpukan layar dengan [AuthGate].
void goToAuthGate(BuildContext context) {
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const AuthGate()), (r) => false);
}

/// Menentukan layar berikutnya dari status akun di server (GET /me),
/// sehingga pengguna yang menutup aplikasi di tengah pendaftaran
/// melanjutkan dari langkah yang benar:
/// unverified → OTP, pending_verification → verifikasi identitas,
/// verified tanpa PIN → buat PIN, selain itu → beranda.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<Widget> _next;

  @override
  void initState() {
    super.initState();
    _next = _resolve();
  }

  Future<Widget> _resolve() async {
    if (await TokenStorage.getAccessToken() == null) return const LoginScreen();
    final Map<String, dynamic> me;
    try {
      me = await AuthRepository().me();
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await TokenStorage.clear();
        return const LoginScreen();
      }
      return _Message(
        icon: Icons.wifi_off,
        title: 'Tidak dapat terhubung',
        body: e.message,
        actionLabel: 'Coba lagi',
        onAction: () => setState(() => _next = _resolve()),
      );
    }
    switch (me['status'] as String?) {
      case 'unverified':
        return OtpScreen(phoneNumber: me['phone_number'] as String);
      case 'pending_verification':
        return const IdentityVerificationScreen();
      case 'verified':
        return me['pin_set'] == true ? const RootShell() : const PinSetupScreen();
      default: // rejected | suspended
        return _Message(
          icon: Icons.block,
          title: 'Akun tidak dapat digunakan',
          body: 'Verifikasi identitas ditolak atau akun ditangguhkan. Hubungi layanan pelanggan.',
          actionLabel: 'Keluar',
          onAction: () async {
            await AuthRepository().logout();
            if (mounted) setState(() => _next = _resolve());
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _next,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return snapshot.data ?? const LoginScreen();
      },
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;
  const _Message({required this.icon, required this.title, required this.body, required this.actionLabel, required this.onAction});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 48, color: AppColors.textSecondary),
              const SizedBox(height: 16),
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(body, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      ),
    );
  }
}
