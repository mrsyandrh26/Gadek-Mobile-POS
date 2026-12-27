import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme/gadek_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables securely
  await dotenv.load(fileName: '.env');

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  runApp(const GadekPosApp());
}

final supabase = Supabase.instance.client;

class GadekPosApp extends StatelessWidget {
  const GadekPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gadek Mobile POS',
      debugShowCheckedModeBanner: false,
      theme: GadekTheme.lightTheme,
      home: supabase.auth.currentSession != null
          ? const MainShell()
          : const LoginScreen(),
    );
  }
}
