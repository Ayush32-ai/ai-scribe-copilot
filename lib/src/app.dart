import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'config/config.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _initialized = false;
  String? _initError;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      await Hive.initFlutter();
      await Config.instance.load();
      setState(() {
        _initialized = true;
      });
    } catch (e) {
      setState(() {
        _initError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null) {
      return Scaffold(body: Center(child: Text('Init error: $_initError')));
    }
    if (!_initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Check if user is logged in with Firebase
    if (FirebaseAuth.instance.currentUser == null) {
      return LoginPage(
        onLoginSuccess: (token) async {
          await Config.instance.saveAuthToken(token);
          await Config.instance.saveUserEmail(
            FirebaseAuth.instance.currentUser!.email!,
          );
          final firebaseUid = FirebaseAuth.instance.currentUser!.uid;
          await Config.instance.saveUserId(firebaseUid);
          print('Login successful, Firebase UID saved: $firebaseUid');
          // Trigger rebuild to show home page
          setState(() {});
        },
      );
    }
    return const HomePage();
  }
}
