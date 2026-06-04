import 'package:flutter/material.dart';
import 'package:push_noti/screens/login_screen.dart';
import 'package:push_noti/screens/test_screen.dart';
import 'package:push_noti/services/app_background_service.dart';
import 'package:push_noti/services/session_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppBackgroundService.initialize();
  runApp(const PushNotiApp());
}

class PushNotiApp extends StatelessWidget {
  const PushNotiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ERPNext Push Noti',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      routes: {
        '/login': (_) => const LoginScreen(),
      },
      home: const _SplashRouter(),
    );
  }
}

class _SplashRouter extends StatefulWidget {
  const _SplashRouter();

  @override
  State<_SplashRouter> createState() => _SplashRouterState();
}

class _SplashRouterState extends State<_SplashRouter> {
  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    final session = await SessionStorage.getSession();
    if (!mounted) return;
    if (session != null) {
      await AppBackgroundService.requestPermissions();
      await AppBackgroundService.start(employeeId: session.employeeId);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => TestScreen(session: session)),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
