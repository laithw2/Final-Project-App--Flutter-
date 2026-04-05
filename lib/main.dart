import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'features/auth/data/api_auth_service.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/dashboard/presentation/officer_home_screen.dart';
import 'features/dashboard/presentation/worker_home_screen.dart';
import 'features/dashboard/presentation/admin_home_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Salamtak - PPE App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF005EA4),
        scaffoldBackgroundColor: const Color(0xFFF7F9FB),
        textTheme: GoogleFonts.interTextTheme(),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F9FB),
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      initialRoute: '/login',
      routes: {
        '/login': (context) => LoginScreen(authService: ApiAuthService()),
        '/officer-home': (context) => const OfficerHomeScreen(),
        '/worker-home': (context) => const WorkerHomeScreen(),
        '/admin-home': (context) => const AdminHomeScreen(),
      },
    );
  }
}
