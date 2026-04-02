import 'package:flutter/material.dart';
import 'screens/login_screen.dart';

void main() {
  runApp(const PetScanApp());
}

class PetScanApp extends StatelessWidget {
  const PetScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PetScan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.dark,
        ),
        fontFamily: 'Roboto',
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0D0D1A),
      ),
      home: PetScanLoginPage(key: ValueKey('auth_glass_${DateTime.now().millisecondsSinceEpoch}')),
    );
  }
}
