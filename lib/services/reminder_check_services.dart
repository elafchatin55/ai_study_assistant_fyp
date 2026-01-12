// Create a new service for reminder checks
import 'dart:async';

import 'package:ai_study_assistant/services/firebase_service.dart';
import 'package:ai_study_assistant/services/notification_service.dart';

class ReminderCheckService {
  static final ReminderCheckService _instance = ReminderCheckService._internal();
  factory ReminderCheckService() => _instance;
  ReminderCheckService._internal();

  final FirebaseService _firebaseService = FirebaseService();
  final NotificationService _notificationService = NotificationService();
  Timer? _checkTimer;

  void startReminderChecking() {
    // Check every minute
    _checkTimer = Timer.periodic(Duration(minutes: 1), (timer) {
      _checkPendingReminders();
    });
  }

  void stopReminderChecking() {
    _checkTimer?.cancel();
    _checkTimer = null;
  }

  Future<void> _checkPendingReminders() async {
    try {
      final reminders = await _firebaseService.getReminders();
      final now = DateTime.now();

      for (final reminder in reminders) {
        final reminderTime = reminder['reminder_time'];
        final isNotified = reminder['is_notified'] ?? false;
        final isRead = reminder['is_read'] ?? false;

        // Check if it's time to send notification and not already notified
        if (reminderTime.isBefore(now) && !isNotified && !isRead) {
          // Send notification
          await _notificationService.showImmediateReminder(
            title: reminder['title'],
            body: 'Time to study: ${reminder['title']}',
          );

          // Mark as notified
          await _firebaseService.markReminderAsNotified(reminder['id']);
          
          print('🔔 Sent notification for reminder: ${reminder['title']}');
        }
      }
    } catch (e) {
      print('❌ Error checking reminders: $e');
    }
  }
}