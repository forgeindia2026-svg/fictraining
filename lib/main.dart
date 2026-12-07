import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'state/training_controller.dart';

void main() {
  runApp(const FicBankingTrainingApp());
}

class FicBankingTrainingApp extends StatefulWidget {
  const FicBankingTrainingApp({super.key});

  @override
  State<FicBankingTrainingApp> createState() => _FicBankingTrainingAppState();
}

class _FicBankingTrainingAppState extends State<FicBankingTrainingApp> {
  final TrainingController _controller = TrainingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FIC Banking Training',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_controller.isLoggedIn) {
            return LoginScreen(controller: _controller);
          }
          return DashboardScreen(controller: _controller);
        },
      ),
    );
  }
}
