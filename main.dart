import 'package:flutter/material.dart';

import 'state.dart';
import 'ui/home.dart';
import 'ui/login.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  runApp(AppScope(state: state, child: const LessonsApp()));
}

class LessonsApp extends StatelessWidget {
  const LessonsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'منصتي التعليمية',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
      ),
      // واجهة عربية من اليمين لليسار
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const _Gate(),
    );
  }
}

/// يعرض شاشة الدخول أول مرة فقط، ثم الشاشة الرئيسية.
class _Gate extends StatelessWidget {
  const _Gate();
  @override
  Widget build(BuildContext context) =>
      AppScope.of(context).loginDone ? const HomeScreen() : const LoginScreen();
}
