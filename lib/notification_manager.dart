import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';
import 'package:ai_study_assistant/services/notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class NotificationManager {
  static final NotificationManager _instance = NotificationManager._internal();
  factory NotificationManager() => _instance;
  NotificationManager._internal();

  final FirebaseService _firebaseService = FirebaseService();
  final NotificationService _notificationService = NotificationService();
  StreamSubscription<QuerySnapshot>? _flagsSubscription;
  StreamSubscription<RemoteMessage>? _foregroundMessageSubscription;
  int _lastFlagCount = 0;

    NotificationService get notificationService => _notificationService;


  // Callback for navigation
  Function()? onNotificationTap;

  Future<void> initialize({Function()? onNotificationTapCallback}) async {
    onNotificationTap = onNotificationTapCallback;
    await _setupFlagsListener();
    await _setupForegroundMessageListener();
  }

  Future<void> _setupFlagsListener() async {
    _flagsSubscription = _firebaseService.getFlaggedChatsStream().listen(
      (QuerySnapshot snapshot) async {
        final currentCount = snapshot.size;
        
        // Only show notification if new flags are added
        if (currentCount > _lastFlagCount && _lastFlagCount > 0) {
          final newFlagsCount = currentCount - _lastFlagCount;
          final latestFlag = snapshot.docs.first.data() as Map<String, dynamic>;
          
          await _notificationService.showFlagNotification(
            userName: 'User',
            messagePreview: _truncateMessage(latestFlag['message_text'] ?? ''),
            flagCount: newFlagsCount,
          );
        }
        
        _lastFlagCount = currentCount;
      },
      onError: (error) {
        print('Error in flags listener: $error');
      },
    );
  }

  Future<void> _setupForegroundMessageListener() async {
    _foregroundMessageSubscription = _notificationService.foregroundMessageStream.listen(
      (RemoteMessage message) {
        // Handle foreground FCM messages
        print('Received foreground FCM message: ${message.messageId}');
        
        // Update UI or show dialog
        _handleForegroundFCMessage(message);
      },
    );
  }

  void _handleForegroundFCMessage(RemoteMessage message) {
    // You can show a dialog or update the UI when app is in foreground
    // For now, we'll just show the local notification
    final notification = message.notification;
    if (notification != null) {
      _notificationService.showFlagNotification(
        userName: 'User',
        messagePreview: notification.body ?? 'New flagged response',
        flagCount: 1,
      );
    }
  }

  String _truncateMessage(String message, {int maxLength = 50}) {
    if (message.length <= maxLength) return message;
    return '${message.substring(0, maxLength)}...';
  }

  Future<int> getPendingFlagsCount() async {
    return await _firebaseService.getPendingFlagsCount();
  }

  // Handle notification tap
  void handleNotificationTap() {
    if (onNotificationTap != null) {
      onNotificationTap!();
    }
  }

  // Dispose all listeners
  void dispose() {
    _flagsSubscription?.cancel();
    _foregroundMessageSubscription?.cancel();
    _notificationService.dispose();
  }
}