import 'package:flutter/material.dart';
import 'package:push_noti/config/frappe_config.dart';
import 'package:push_noti/screens/test_screen.dart';
import 'package:push_noti/services/app_background_service.dart';
import 'package:push_noti/services/frappe_auth_service.dart';
import 'package:push_noti/services/session_storage.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _siteController = TextEditingController(text: FrappeConfig.baseUrl);
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _siteController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final siteUrl = _siteController.text.trim().replaceAll(RegExp(r'/+$'), '');
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (siteUrl.isEmpty || username.isEmpty || password.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Enter site URL, username and password';
      });
      return;
    }

    FrappeAuthService? auth;
    try {
      auth = FrappeAuthService(baseUrl: siteUrl);
      final session = await auth.login(username: username, password: password);

      await SessionStorage.saveSession(session);
      await AppBackgroundService.requestPermissions();
      await AppBackgroundService.start(employeeId: session.employeeId);

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => TestScreen(session: session),
        ),
      );
    } on FrappeAuthException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Login failed: $e';
        _loading = false;
      });
    } finally {
      auth?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ERPNext Login')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Sign in with ERPNext/Frappe. Your Employee ID (e.g. HR-EMP-00001) '
              'is loaded automatically and used for user-specific MQTT topics.',
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _siteController,
              decoration: const InputDecoration(
                labelText: 'ERPNext Site URL',
                hintText: 'http://3.81.88.84',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Username / Email',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : _login,
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Login & Start Service'),
            ),
          ],
        ),
      ),
    );
  }
}
