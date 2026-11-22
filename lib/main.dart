import 'package:flutter/material.dart';

import 'core/api/api_client.dart';
import 'core/navigation/auth_gate.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Sesi berakhir (refresh token ditolak) di layar mana pun → kembali ke Masuk.
  ApiClient.onSessionExpired = () {
    appNavigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen(notice: 'Sesi Anda berakhir. Silakan masuk kembali.')),
      (r) => false,
    );
  };
  runApp(const MeteraiKuApp());
}

class MeteraiKuApp extends StatelessWidget {
  const MeteraiKuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MeteraiKu',
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavigatorKey,
      theme: AppTheme.light,
      home: const AuthGate(),
    );
  }
}
