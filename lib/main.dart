import 'package:ai_study_assistant/quiz_generator_page.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:ai_study_assistant/services/auth_service.dart';
import 'package:ai_study_assistant/services/reminder_check_services.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:ai_study_assistant/services/notification_service.dart';
import 'package:ai_study_assistant/utils/constants.dart';

// Import pages
import 'package:ai_study_assistant/login.dart';
import 'package:ai_study_assistant/register.dart';
import 'package:ai_study_assistant/home_page.dart';
import 'package:ai_study_assistant/dashboard_page.dart';
import 'package:ai_study_assistant/ask_answer_chat.dart';
import 'package:ai_study_assistant/schedule.dart';
import 'package:ai_study_assistant/reminders.dart';
import 'package:ai_study_assistant/progress.dart';
import 'package:ai_study_assistant/review_flag_response.dart';
import 'package:ai_study_assistant/system_usage.dart';
import 'package:ai_study_assistant/user_management.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load environment variables (e.g., GEMINI_API_KEY) without failing startup
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint('dotenv not loaded, continuing with defaults: $e');
  }
  await Firebase.initializeApp();
  await NotificationService().initialize();
  // ReminderCheckService().startReminderChecking();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Study Assistant',
      theme: ThemeData(
        primaryColor: Constants.primaryColor,
        scaffoldBackgroundColor: Constants.backgroundColor,
        fontFamily: 'Roboto',
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: Constants.primaryColor),
        ),
      ),
      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/': (context) => const AuthWrapper(),
        '/login': (context) => const LoginPage(),
        '/register': (context) => const RegisterPage(),
        '/home': (context) => const HomePage(),
        '/dashboard': (context) => const DashboardPage(),
        '/reminders': (context) => const RemindersPage(),
        '/progress': (context) => const ProgressPage(),
        '/ask_answer_chat': (context) => AskAnswerChatPage(),
        '/schedule': (context) => SchedulePage(),
        '/flag_response': (context) => ReviewFlaggedResponsesPage(),
        '/system_usage': (context) => SystemUsageOverviewPage(),
        '/user_management': (context) => UserManagementPage(),
        '/quiz_generator': (context) => QuizGeneratorPage(),
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      Navigator.pushReplacementNamed(context, '/');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Constants.primaryColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                Icons.school,
                size: 60,
                color: Constants.primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'AI Study Assistant',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your Intelligent Learning Companion',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white70,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 40),
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              strokeWidth: 3,
            ),
          ],
        ),
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final AuthService _authService = AuthService();
  String? _userRole;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();

    _checkAuthState();
  }

  Future<void> _checkAuthState() async {
    final isLoggedIn = await _authService.isUserLoggedIn();

    if (isLoggedIn) {
      final userProfile = await _authService.getCurrentUserProfile();
      if (mounted) {
        setState(() {
          _userRole = userProfile?['role'];
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Constants.primaryColor),
        ),
      );
    }

    if (_userRole != null) {
      if (_userRole == 'admin') {
        return const DashboardPage();
      } else {
        return const HomePage();
      }
    } else {
      return const LoginPage();
    }
  }
}

// Global AuthService instance
final authService = AuthService();
