import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/services/fcm_service.dart';
import 'core/services/in_app_notification_service.dart';
import 'features/auth/data/auth_api_service.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/dashboard/presentation/officer_home_screen.dart';
import 'features/dashboard/presentation/worker_home_screen.dart';
import 'features/dashboard/presentation/admin_home_screen.dart';
import 'features/safety_alerts/presentation/officer/officer_alerts_view.dart';
import 'features/safety_alerts/presentation/officer/incident_detail_view.dart';
import 'features/safety_alerts/data/alert_model.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase & FCM (safe — no crash if google-services.json is absent)
  await FcmService.init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();

    // Wire up the global in-app notification service to the navigator overlay
    InAppNotificationService.instance.navigatorKey = _navigatorKey;

    // Handle FCM notification tap → navigate to IncidentDetailView
    FcmService.onNotificationTap = (alertId) {
      // Build a minimal placeholder alert to open the detail screen.
      // In a real implementation this would fetch the alert by ID from the API.
      final placeholderAlert = AlertModel(
        alertId:   alertId,
        type:      AlertType.unknown,
        rawType:   '',
        name:      '',
        timestamp: DateTime.now(),
        conf:      false,
        message:   '',
      );

      _navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => IncidentDetailView(
            alert: placeholderAlert,
            token: '',   // will be empty until we add global state; OK for routing
          ),
        ),
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Salamtak - PPE App',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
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
        '/login': (context) => LoginScreen(authService: AuthApiService()),
        '/officer-home': (context) => const OfficerHomeScreen(),
        '/worker-home': (context) => const WorkerHomeScreen(),
        '/admin-home': (context) => const AdminHomeScreen(),
      },
      onGenerateRoute: (settings) {
        // ── /officer-alerts ────────────────────────────────────────────────
        if (settings.name == '/officer-alerts') {
          final args = settings.arguments as Map<String, String>?;
          final token  = args?['token']  ?? '';
          return MaterialPageRoute(
            builder: (_) => OfficerAlertsView(token: token),
          );
        }

        // ── /incident-detail ───────────────────────────────────────────────
        if (settings.name == '/incident-detail') {
          final args = settings.arguments as Map<String, dynamic>?;
          final alert = args?['alert'] as AlertModel?;
          final token = args?['token'] as String? ?? '';
          if (alert != null) {
            return MaterialPageRoute(
              builder: (_) => IncidentDetailView(alert: alert, token: token),
            );
          }
        }

        return null;
      },
    );
  }
}
