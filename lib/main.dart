import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'state/training_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FicBankingTrainingApp());
}

class FicBankingTrainingApp extends StatefulWidget {
  const FicBankingTrainingApp({super.key, this.controller});

  final TrainingController? controller;

  @override
  State<FicBankingTrainingApp> createState() => _FicBankingTrainingAppState();
}

class _FicBankingTrainingAppState extends State<FicBankingTrainingApp> {
  late final TrainingController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TrainingController();
    if (_ownsController) {
      _controller.restoreSavedSession();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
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
          if (_controller.isRestoringSession) {
            return Scaffold(
              backgroundColor: const Color(0xFF0B193D),
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/images/fic_logo.png',
                        width: 78,
                        height: 78,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!_controller.isLoggedIn) {
            return LoginScreen(controller: _controller);
          }
          return DashboardScreen(controller: _controller);
        },
      ),
    );
  }
}
