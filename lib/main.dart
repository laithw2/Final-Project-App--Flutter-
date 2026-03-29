import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'services/mock_auth_service.dart';
import 'screens/login_screen.dart';
import 'screens/officer_home_screen.dart';
import 'screens/worker_home_screen.dart';
import 'screens/admin_home_screen.dart';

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
        '/login': (context) => LoginScreen(authService: MockAuthService()),
        '/officer-home': (context) => const OfficerHomeScreen(),
        '/worker-home': (context) => const WorkerHomeScreen(),
        '/admin-home': (context) => const AdminHomeScreen(),
      },
    );
  }
}
