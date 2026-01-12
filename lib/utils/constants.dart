import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class Constants {
  // Colors
  static const Color primaryColor = Color(0xFF6C63FF);
  static const Color secondaryColor = Color(0xFF4A44B5);
  static const Color accentColor = Color(0xFFFF6584);
  static const Color backgroundColor = Color(0xFFF5F7FA);
  static const Color whiteColor = Color(0xFFFFFFFF);
  static const Color blackColor = Color(0xFF000000);
  static const Color greyColor = Color(0xFF9E9E9E);
  static const Color lightGreyColor = Color(0xFFE0E0E0);
  static const Color darkGreyColor = Color(0xFF424242);
  static const Color redColor = Color(0xFFF44336);
  static const Color greenColor = Color(0xFF4CAF50);
  static const Color orangeColor = Color(0xFFFF9800);
  static const Color blueColor = Color(0xFF2196F3);
  static const Color yellowColor = Color(0xFFFFEB3B);

  // Text Colors
  static const Color primaryTextColor = Color(0xFF333333);
  static const Color secondaryTextColor = Color(0xFF666666);
  static const Color hintTextColor = Color(0xFF999999);

  // Notification Channels
  static const String reminderChannel = 'reminder_channel';
  static const String flagChannel = 'flag_channel';
  static const bool isProduction = bool.fromEnvironment('dart.vm.product');

  // Notification types
  static const String notificationTypeReminder = 'reminder';
  static const String notificationTypeFlag = 'flag';
  static const String notificationTypeSystem = 'system';

  // Gemini API
  static String get geminiApiKey {
    final key = dotenv.env['GEMINI_API_KEY'];
    if (key == null || key.isEmpty) {
      throw Exception(
        'GEMINI_API_KEY not found in .env file. Please add it to your .env file.',
      );
    }
    return key;
  }

  static const String geminiApiUrl =
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent";
  static const String geminiProUrl =
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent";

  // App Info
  static const String appName = "AI Study Assistant";
  static const String appVersion = "1.0.0";

  // Firebase Collections
  static const String usersCollection = "users";
  static const String chatSessionsCollection = "chat_sessions";
  static const String chatMessagesCollection = "chat_messages";
  static const String schedulesCollection = "schedules";
  static const String remindersCollection = "reminders";
  static const String flaggedChatsCollection = "flagged_chats";
  static const String systemMetricsCollection = "system_metrics";

  // Collections
  static const String quizSessionsCollection = 'quiz_sessions';

  // Quiz subjects
  static const List<String> quizSubjects = [
    'Mathematics',
    'Science',
    'History',
    'English',
    'Geography',
    'Computer Science',
    'Biology',
    'Chemistry',
    'Physics',
    'General Knowledge',
  ];

  // Quiz question counts
  static const List<int> questionCounts = [5, 10, 15, 20];
}
