import 'dart:async';

import 'package:ai_study_assistant/services/firebase_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:firebase_messaging/firebase_messaging.dart'; // Add this import

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  print('Notification tapped in background: ${notificationResponse.id}');
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await FirebaseService().handleBackgroundNotification(message);
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;

  // Stream for foreground messages
  final StreamController<RemoteMessage> _foregroundMessageStream =
      StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get foregroundMessageStream =>
      _foregroundMessageStream.stream;

  Future<void> initialize() async {
    try {
      tz.initializeTimeZones();
      final location = tz.getLocation(tz.local.name);
      print('Initialized timezone: ${location.name}');
    } catch (e) {
      print('Error initializing timezones: $e');
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    // Request permissions
    await _requestPermissions();

    // Initialize local notifications
    await _initializeLocalNotifications();

    // Initialize Firebase Messaging
    await _initializeFirebaseMessaging();

    // Create notification channels
    await _createNotificationChannels();
  }

  Future<void> _requestPermissions() async {
    final settings = await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    print('Permission status: ${settings.authorizationStatus}');
  }

  Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    final DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
          onDidReceiveLocalNotification: (id, title, body, payload) async {},
        );

    final InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await notificationsPlugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        print('Notification tapped in foreground: ${details.id}');
        _handleNotificationTap(details);
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );
  }

  Future<void> _initializeFirebaseMessaging() async {
    // Get FCM token
    String? token = await _firebaseMessaging.getToken();
    print('FCM Token: $token');

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('Received foreground message: ${message.messageId}');
      _handleForegroundMessage(message);
    });

    // Handle background messages
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print(
        'App opened from background via notification: ${message.messageId}',
      );
      _handleBackgroundMessage(message);
    });

    // Handle terminated app state
    RemoteMessage? initialMessage = await _firebaseMessaging
        .getInitialMessage();
    if (initialMessage != null) {
      print('App opened from terminated state: ${initialMessage.messageId}');
      _handleTerminatedMessage(initialMessage);
    }

    // Setup background message handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  void _handleForegroundMessage(RemoteMessage message) {
    // Add to stream for UI updates
    _foregroundMessageStream.add(message);

    // Show local notification
    _showLocalNotificationFromMessage(message);
  }

  void _handleBackgroundMessage(RemoteMessage message) {
    // Navigate to appropriate screen when app is opened from background
    _navigateToFlagResponse();
  }

  void _handleTerminatedMessage(RemoteMessage message) {
    // Navigate to appropriate screen when app is opened from terminated state
    _navigateToFlagResponse();
  }

  void _handleNotificationTap(NotificationResponse response) {
    // Handle local notification tap
    _navigateToFlagResponse();
  }

  void _navigateToFlagResponse() {
    // This will be handled by the main app router
    // We'll use a global navigator key or method callback
  }

  Future<void> _showLocalNotificationFromMessage(RemoteMessage message) async {
    final notification = message.notification;
    final android = message.notification?.android;

    if (notification != null) {
      AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        android?.channelId ?? 'flag_channel',
        'Flag Notifications',
        channelDescription: 'Channel for flagged content notifications',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        color: Colors.orange,
      );

      DarwinNotificationDetails iosDetails = DarwinNotificationDetails();

      NotificationDetails details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await notificationsPlugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        notification.title ?? 'New Flagged Response',
        notification.body ?? 'You have new flagged responses to review',
        details,
        payload: message.data['route'] ?? '/flag_response',
      );
    }
  }

  Future<void> _createNotificationChannels() async {
    const AndroidNotificationChannel flagChannel = AndroidNotificationChannel(
      'flag_channel',
      'Flag Notifications',
      description: 'Channel for flagged content notifications',
      importance: Importance.high,
      playSound: true,
    );

    const AndroidNotificationChannel reminderChannel =
        AndroidNotificationChannel(
          'reminder_channel',
          'Study Reminders',
          description: 'Channel for study reminder notifications',
          importance: Importance.high,
          playSound: true,
        );

    final androidPlugin = notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await androidPlugin?.createNotificationChannel(flagChannel);
    await androidPlugin?.createNotificationChannel(reminderChannel);
  }

  // Method to show flag notification
  Future<void> showFlagNotification({
    required String userName,
    required String messagePreview,
    required int flagCount,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'flag_channel',
          'Flag Notifications',
          channelDescription: 'Channel for flagged content notifications',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          colorized: true,
          color: Colors.orange,
          styleInformation: BigTextStyleInformation(''),
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails();

    final NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await notificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      'New Flagged Response',
      flagCount > 1
          ? 'You have $flagCount pending flagged responses to review'
          : 'New flagged response from $userName: "$messagePreview"',
      details,
      payload: '/flag_response',
    );
  }

  // Send FCM notification to admin (you'll need a backend for this)
  Future<void> sendFCMNotificationToAdmin({
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    // This would typically be handled by your backend server
    // For demo purposes, we'll show local notification
    await showFlagNotification(
      userName: 'User',
      messagePreview: body,
      flagCount: 1,
    );
  }

  // In NotificationService class - Add this method
Future<void> showImmediateReminder({
  required String title,
  required String body,
}) async {
  try {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'reminder_channel',
      'Study Reminders',
      channelDescription: 'Channel for study reminder notifications',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      autoCancel: true,
      styleInformation: BigTextStyleInformation(''),
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await notificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch % 1000000, // Safe ID
      title,
      body,
      details,
    );

    print('🔔 Immediate reminder shown: $title');
  } catch (e) {
    print('❌ Error showing immediate reminder: $e');
    rethrow;
  }
}

  // Schedule reminder (existing code)
// In NotificationService class - Update the scheduleReminder method
Future<void> scheduleReminder({
  required int id,
  required String title,
  required String body,
  required tz.TZDateTime scheduledDate,
  required String repeat,
  required List<int> days,
}) async {
  try {
    print('🔔 Scheduling reminder:');
    print('   - ID: $id');
    print('   - Title: $title');
    print('   - Body: $body');
    print('   - Scheduled: $scheduledDate');
    print('   - Repeat: $repeat');
    print('   - Days: $days');

    NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        'reminder_channel',
        'Study Reminders',
        channelDescription: 'Channel for study reminder notifications',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        autoCancel: true,
        styleInformation: BigTextStyleInformation(''),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    if (repeat.toLowerCase() == 'daily') {
      // For daily repeats, use time component matching
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        _nextInstanceOfTime(scheduledDate.hour, scheduledDate.minute),
        details,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } else if (repeat.toLowerCase() == 'weekly' && days.isNotEmpty) {
      // For weekly repeats on specific days
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        _nextInstanceOfDayAndTime(days.first, scheduledDate.hour, scheduledDate.minute),
        details,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    } else if (repeat.toLowerCase() == 'monthly') {
      // For monthly repeats
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        _nextInstanceOfMonthly(scheduledDate.day, scheduledDate.hour, scheduledDate.minute),
        details,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
      );
    } else {
      // For one-time reminders
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }

    print('✅ Reminder scheduled successfully!');
  } catch (e) {
    print('❌ Error in scheduleReminder: $e');
    rethrow;
  }
}
Future<void> scheduleExactReminder({
  required int id,
  required String title,
  required String body,
  required tz.TZDateTime scheduledTime,
  required String repeat,
}) async {
  try {
    print('🔔 Scheduling EXACT reminder:');
    print('   - ID: $id');
    print('   - Title: $title');
    print('   - Scheduled: $scheduledTime');
    print('   - Repeat: $repeat');

    final NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        'reminder_channel',
        'Study Reminders',
        channelDescription: 'Channel for study reminder notifications',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        autoCancel: true,
        styleInformation: BigTextStyleInformation(''),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    if (repeat.toLowerCase() == 'daily') {
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledTime,
        details,
        uiLocalNotificationDateInterpretation: 
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } else if (repeat.toLowerCase() == 'weekly') {
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledTime,
        details,
        uiLocalNotificationDateInterpretation: 
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    } else if (repeat.toLowerCase() == 'monthly') {
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledTime,
        details,
        uiLocalNotificationDateInterpretation: 
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
      );
    } else {
      // One-time reminder - use exact scheduling
      await notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledTime,
        details,
        uiLocalNotificationDateInterpretation: 
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }

    print('✅ EXACT reminder scheduled successfully!');
  } catch (e) {
    print('❌ Error in scheduleExactReminder: $e');
    rethrow;
  }
}
// Helper methods for scheduling
tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
  final now = tz.TZDateTime.now(tz.local);
  var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
  if (scheduledDate.isBefore(now)) {
    scheduledDate = scheduledDate.add(Duration(days: 1));
  }
  return scheduledDate;
}

tz.TZDateTime _nextInstanceOfDayAndTime(int day, int hour, int minute) {
  final now = tz.TZDateTime.now(tz.local);
  var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
  
  // Find the next occurrence of the specified day
  while (scheduledDate.weekday != day || scheduledDate.isBefore(now)) {
    scheduledDate = scheduledDate.add(Duration(days: 1));
  }
  
  return scheduledDate;
}

tz.TZDateTime _nextInstanceOfMonthly(int day, int hour, int minute) {
  final now = tz.TZDateTime.now(tz.local);
  var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, day, hour, minute);
  
  if (scheduledDate.isBefore(now)) {
    // Move to next month
    scheduledDate = tz.TZDateTime(tz.local, now.year, now.month + 1, day, hour, minute);
  }
  
  return scheduledDate;
}
  /// Shows an immediate notification with the given title
  /// and study reminder details for testing purposes.
  Future<void> showImmediateReminderTest(String title) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'reminder_channel',
          'Study Reminders',
          channelDescription: 'Channel for study reminder notifications',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          color: Colors.blue,
        );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails();

    final NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await notificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      '📚 Study Reminder',
      title,
      details,
    );
  }

  // Other existing methods...
  Future<void> showTestNotification() async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'flag_channel',
          'Flag Notifications',
          channelDescription: 'Channel for flagged content notifications',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          autoCancel: false,
        );

    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    await notificationsPlugin.show(
      999,
      'Test Notification',
      'This is a test notification',
      details,
      payload: '/flag_response',
    );
  }

  Future<void> cancelReminder(int id) async {
    try {
      await notificationsPlugin.cancel(id);
      print('Cancelled notification with id: $id');
    } catch (e) {
      print('Error cancelling notification: $e');
    }
  }

  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    try {
      return await notificationsPlugin.pendingNotificationRequests();
    } catch (e) {
      print('Error getting pending notifications: $e');
      return [];
    }
  }

  // Clean up
  void dispose() {
    _foregroundMessageStream.close();
  }
}
