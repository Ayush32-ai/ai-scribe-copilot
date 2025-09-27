import 'package:flutter/material.dart';

import '../config/config.dart';
import '../pages/login_page.dart';

class AuthGuard extends StatefulWidget {
  const AuthGuard({super.key, required this.child});

  final Widget child;

  @override
  State<AuthGuard> createState() => _AuthGuardState();
}

class _AuthGuardState extends State<AuthGuard> {
  bool _checkingAuth = true;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    final token = await Config.instance.authTokenOrNull;
    setState(() {
      _isAuthenticated = token != null && token.isNotEmpty;
      _checkingAuth = false;
    });
  }

  Future<void> _onLoginSuccess(String token) async {
    await Config.instance.saveAuthToken(token);
    setState(() {
      _isAuthenticated = true;
    });
  }

  // Logout handled by pages; guard only flips to login if token removed

  @override
  Widget build(BuildContext context) {
    if (_checkingAuth) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!_isAuthenticated) {
      return LoginPage(onLoginSuccess: _onLoginSuccess);
    }

    return widget.child;
  }
}
