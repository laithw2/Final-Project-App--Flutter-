import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/user_model.dart';

class WorkerHomeScreen extends StatelessWidget {
  const WorkerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = ModalRoute.of(context)?.settings.arguments as AppUser?;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FB),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFF7F9FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Worker Dashboard',
          style: GoogleFonts.manrope(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF191C1E),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.logout_rounded,
              color: Color(0xFF717880),
            ),
            onPressed: () {
              Navigator.pushReplacementNamed(context, '/login');
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBE7F5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.engineering_outlined,
                  size: 48,
                  color: Color(0xFF48626E),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Welcome, ${user?.displayName ?? 'Worker'}',
                style: GoogleFonts.manrope(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF191C1E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Worker Dashboard — Coming Soon',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF48626E),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
