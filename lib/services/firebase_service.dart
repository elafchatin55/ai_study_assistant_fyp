import 'package:ai_study_assistant/models/quiz_model.dart';
import 'package:ai_study_assistant/services/notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:ai_study_assistant/models/schedule_item.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final AuthService _authService = AuthService();

  // Get current user ID from AuthService - FIXED: Make it a method, not a getter
  Future<String?> getCurrentUserId() async =>
      await _authService.getCurrentUserId();

  // User Management
  Future<void> createUserProfile({
    required String userId,
    required String fullName,
    required String email,
    required String role,
    required int status,
  }) async {
    await _firestore.collection(Constants.usersCollection).doc(userId).set({
      'full_name': fullName,
      'email': email,
      'role': role,
      'status': status,
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    final doc = await _firestore
        .collection(Constants.usersCollection)
        .doc(userId)
        .get();
    return doc.exists ? doc.data() : null;
  }

  Future<void> updateUserProfile({
    required String userId,
    required String fullName,
    required String email,
    required String role,
    required int status,
  }) async {
    await _firestore.collection(Constants.usersCollection).doc(userId).update({
      'full_name': fullName,
      'email': email,
      'role': role,
      'status': status,
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final snapshot = await _firestore
        .collection(Constants.usersCollection)
        .orderBy('full_name')
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        ...data,
        'created_at': data['created_at']?.toDate() ?? DateTime.now(),
        'updated_at': data['updated_at']?.toDate() ?? DateTime.now(),
      };
    }).toList();
  }

  Future<void> deleteUser(String userId) async {
    await _firestore.collection(Constants.usersCollection).doc(userId).delete();
  }

  Future<void> toggleUserStatus(String userId, int currentStatus) async {
    await _firestore.collection(Constants.usersCollection).doc(userId).update({
      'status': currentStatus == 1 ? 0 : 1,
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final snapshot = await _firestore
        .collection(Constants.usersCollection)
        .where('full_name', isGreaterThanOrEqualTo: query)
        .where('full_name', isLessThan: query + 'z')
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        ...data,
        'created_at': data['created_at']?.toDate() ?? DateTime.now(),
      };
    }).toList();
  }

  // Chat Sessions
  Future<String> createChatSession(String title) async {
    final userId = await getCurrentUserId(); // FIXED: Added await
    final docRef = await _firestore
        .collection(Constants.chatSessionsCollection)
        .add({
          'title': title,
          'user_id': userId, // FIXED: Now using the actual userId string
          'created_at': FieldValue.serverTimestamp(),
        });
    return docRef.id;
  }

  Future<List<Map<String, dynamic>>> getChatSessions() async {
    final userId = await getCurrentUserId(); // FIXED: Added await
    final snapshot = await _firestore
        .collection(Constants.chatSessionsCollection)
        .where('user_id', isEqualTo: userId)
        .orderBy('created_at', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        ...data,
        'created_at': data['created_at']?.toDate() ?? DateTime.now(),
      };
    }).toList();
  }

Future<void> saveMessage({
  required String chatSessionId,
  required String role,
  required String text,
  required String subject,
  required String time,
  bool hasImage = false,
}) async {
  await _firestore.collection(Constants.chatMessagesCollection).add({
    'chat_session_id': chatSessionId,
    'role': role,
    'text': text,
    'subject': subject,
    'time': time,
    'has_image': hasImage,
    'created_at': FieldValue.serverTimestamp(),
  });
}

  Future<List<Map<String, dynamic>>> getMessages(String chatSessionId) async {
    final snapshot = await _firestore
        .collection(Constants.chatMessagesCollection)
        .where('chat_session_id', isEqualTo: chatSessionId)
        .orderBy('created_at', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        ...data,
        'created_at': data['created_at']?.toDate() ?? DateTime.now(),
      };
    }).toList();
  }

  Future<void> updateChatSessionTitle(String sessionId, String newTitle) async {
    await _firestore
        .collection(Constants.chatSessionsCollection)
        .doc(sessionId)
        .update({'title': newTitle});
  }

  Future<void> deleteChatSession(String sessionId) async {
    // Delete all messages in the session
    final messagesSnapshot = await _firestore
        .collection(Constants.chatMessagesCollection)
        .where('chat_session_id', isEqualTo: sessionId)
        .get();

    final batch = _firestore.batch();
    for (final doc in messagesSnapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();

    // Delete the session
    await _firestore
        .collection(Constants.chatSessionsCollection)
        .doc(sessionId)
        .delete();
  }

  Future<void> updateMessage(
    String messageId,
    String newText, {
    String? subject,
  }) async {
    final updateData = {
      'text': newText,
      'updated_at': FieldValue.serverTimestamp(),
    };

    if (subject != null) {
      updateData['subject'] = subject;
    }

    await _firestore
        .collection(Constants.chatMessagesCollection)
        .doc(messageId)
        .update(updateData);
  }

  Future<void> deleteMessage(String messageId) async {
    await _firestore
        .collection(Constants.chatMessagesCollection)
        .doc(messageId)
        .delete();
  }

  // Schedule Items - FIXED: All methods now properly await the userId
  Future<void> createScheduleItem({
    required String dayOfWeek,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
    required String subject,
    required String description,
  }) async {
    final userId = await getCurrentUserId(); // FIXED: Added await
    await _firestore.collection(Constants.schedulesCollection).add({
      'day_of_week': dayOfWeek,
      'start_time':
          '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}',
      'end_time':
          '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}',
      'subject': subject,
      'description': description,
      'user_id': userId, // FIXED: Now using the actual userId string
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Future<List<ScheduleItem>> getScheduleItems() async {
    final userId = await getCurrentUserId(); // FIXED: Added await
    final snapshot = await _firestore
        .collection(Constants.schedulesCollection)
        .where('user_id', isEqualTo: userId)
        .orderBy('created_at', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return ScheduleItem.fromMap({
        'id': doc.id,
        ...data,
        'created_at': data['created_at']?.toDate().toString() ?? '',
      });
    }).toList();
  }

  Future<List<ScheduleItem>> getScheduleItemsByDay(String day) async {
    final userId = await getCurrentUserId(); // FIXED: Added await
    final snapshot = await _firestore
        .collection(Constants.schedulesCollection)
        .where('user_id', isEqualTo: userId)
        .where('day_of_week', isEqualTo: day)
        .orderBy('start_time', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return ScheduleItem.fromMap({
        'id': doc.id,
        ...data,
        'created_at': data['created_at']?.toDate().toString() ?? '',
      });
    }).toList();
  }

  Future<void> updateScheduleItem({
    required String id,
    required String dayOfWeek,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
    required String subject,
    required String description,
  }) async {
    await _firestore.collection(Constants.schedulesCollection).doc(id).update({
      'day_of_week': dayOfWeek,
      'start_time':
          '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}',
      'end_time':
          '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}',
      'subject': subject,
      'description': description,
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteScheduleItem(String id) async {
    await _firestore.collection(Constants.schedulesCollection).doc(id).delete();
  }

// In FirebaseService class
Stream<QuerySnapshot> getFlaggedChatsStream() {
  return _firestore
      .collection(Constants.flaggedChatsCollection)
      .where('status', isEqualTo: 'pending')
      .snapshots();
}

Future<int> getPendingFlagsCount() async {
  final snapshot = await _firestore
      .collection(Constants.flaggedChatsCollection)
      .where('status', isEqualTo: 'pending')
      .get();
  return snapshot.size;
}

// Update the flagChatMessage method to trigger notifications
Future<void> flagChatMessage({
  required String chatSessionId,
  required String messageText,
  required String incorrectPart,
}) async {
  final userId = await getCurrentUserId();
  await _firestore.collection(Constants.flaggedChatsCollection).add({
    'user_id': userId,
    'chat_session_id': chatSessionId,
    'message_text': messageText,
    'incorrect_part': incorrectPart,
    'status': 'pending',
    'is_read': false,
    'created_at': FieldValue.serverTimestamp(),
  });

  // Trigger notification
  await triggerFlagNotification(
    chatSessionId: chatSessionId,
    messageText: messageText,
    incorrectPart: incorrectPart,
  );
}

  Future<List<Map<String, dynamic>>> getFlaggedChats() async {
    final snapshot = await _firestore
        .collection(Constants.flaggedChatsCollection)
        .orderBy('created_at', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'id': doc.id,
        ...data,
        'created_at': data['created_at']?.toDate() ?? DateTime.now(),
        'resolved_at': data['resolved_at']?.toDate(),
      };
    }).toList();
  }

  Future<void> updateFlaggedChat({
    required String flagId,
    required String status,
  }) async {
    final updateData = {
      'status': status,
      'updated_at': FieldValue.serverTimestamp(),
    };

    if (status == 'approved' || status == 'rejected') {
      updateData['resolved_at'] = FieldValue.serverTimestamp();
    }

    await _firestore
        .collection(Constants.flaggedChatsCollection)
        .doc(flagId)
        .update(updateData);
  }

  Future<void> deleteFlaggedChat(String flagId) async {
    await _firestore
        .collection(Constants.flaggedChatsCollection)
        .doc(flagId)
        .delete();
  }

Future<Map<String, dynamic>> createReminder({
  required String title,
  required DateTime reminderTime,
  required String repeat,
}) async {
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not authenticated');

    final reminderData = {
      'title': title,
      'reminder_time': Timestamp.fromDate(reminderTime),
      'time': DateFormat('HH:mm').format(reminderTime),
      'date': DateFormat('yyyy-MM-dd').format(reminderTime),
      'repeat': repeat,
      'user_id': user.uid,
      'is_read': false,
      'is_notified': false,
      'created_at': FieldValue.serverTimestamp(),
    };

    final docRef = await FirebaseFirestore.instance
        .collection('reminders')
        .add(reminderData);

    // Schedule notification with exact time
    await _scheduleExactNotification(
      reminderId: docRef.id.hashCode.abs() % 2147483647,
      title: title,
      reminderTime: reminderTime,
      repeat: repeat,
    );

    return {
      'id': docRef.id,
      'title': title,
      'reminder_time': reminderTime,
      'time': DateFormat('HH:mm').format(reminderTime),
      'date': DateFormat('yyyy-MM-dd').format(reminderTime),
      'repeat': repeat,
      'is_read': false,
      'is_notified': false,
      'user_id': user.uid,
    };
  } catch (e) {
    print('Error creating reminder: $e');
    throw e;
  }
}

Future<void> _scheduleReminderNotification({
  required int reminderId,
  required String title,
  required DateTime reminderTime,
  required String repeat,
}) async {
  try {
    final now = tz.TZDateTime.now(tz.local);
    final scheduledTime = tz.TZDateTime.from(reminderTime, tz.local);

    print('🎯 Scheduling reminder: "$title" at $scheduledTime');

    // Check if reminder time has passed
    if (scheduledTime.isBefore(now)) {
      print('⏰ Reminder time has passed, scheduling for next occurrence');
      
      if (repeat.toLowerCase() == 'daily') {
        // Schedule for same time tomorrow
        final nextDay = scheduledTime.add(Duration(days: 1));
        await _scheduleSingleNotification(
          id: reminderId,
          title: title,
          scheduledTime: nextDay,
        );
      } else if (repeat.toLowerCase() == 'weekly') {
        // Schedule for same time next week
        final nextWeek = scheduledTime.add(Duration(days: 7));
        await _scheduleSingleNotification(
          id: reminderId,
          title: title,
          scheduledTime: nextWeek,
        );
      } else if (repeat.toLowerCase() == 'monthly') {
        // Schedule for same time next month
        final nextMonth = DateTime(
          scheduledTime.year,
          scheduledTime.month + 1,
          scheduledTime.day,
          scheduledTime.hour,
          scheduledTime.minute,
        );
        await _scheduleSingleNotification(
          id: reminderId,
          title: title,
          scheduledTime: tz.TZDateTime.from(nextMonth, tz.local),
        );
      }
      // For 'never' repeat, don't schedule if time has passed
      return;
    }

    // Schedule the notification
    await _scheduleSingleNotification(
      id: reminderId,
      title: title,
      scheduledTime: scheduledTime,
    );

  } catch (e) {
    print('❌ Error scheduling reminder notification: $e');
    // Fallback: Show immediate notification for debugging
    await NotificationService().showTestNotification();
  }
}
Future<void> _scheduleSingleNotification({
  required int id,
  required String title,
  required tz.TZDateTime scheduledTime,
}) async {
  await NotificationService().scheduleReminder(
    id: id,
    title: title,
    body: 'Time to study: $title',
    scheduledDate: scheduledTime,
    repeat: 'never', // We handle repeating in FirebaseService
    days: [],
  );
}



Future<List<Map<String, dynamic>>> getReminders() async {
  final userId = await getCurrentUserId();
  if (userId == null) return [];
  
  final snapshot = await _firestore
      .collection('reminders')
      .where('user_id', isEqualTo: userId)
      .orderBy('reminder_time', descending: true) // Changed to descending
      .get();

  return snapshot.docs.map((doc) {
    final data = doc.data();
    final reminderTime = data['reminder_time']?.toDate() ?? DateTime.now();
    
    return {
      'id': doc.id,
      'title': data['title'] ?? '',
      'reminder_time': reminderTime,
      'time': data['time'] ?? DateFormat('HH:mm').format(reminderTime),
      'date': data['date'] ?? DateFormat('yyyy-MM-dd').format(reminderTime),
      'repeat': data['repeat'] ?? 'Never',
      'is_read': data['is_read'] ?? false,
      'is_notified': data['is_notified'] ?? false,
      'user_id': data['user_id'] ?? userId,
      'created_at': data['created_at']?.toDate() ?? DateTime.now(),
      'read_at': data['read_at']?.toDate(),
      'notified_at': data['notified_at']?.toDate(),
    };
  }).toList();
}
Future<Map<String, dynamic>> updateReminder({
  required String id,
  required String title,
  required DateTime reminderTime,
  required String repeat,
}) async {
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not authenticated');

    // Cancel existing notification first
    await NotificationService().cancelReminder(id.hashCode.abs() % 2147483647);

    final updateData = {
      'title': title,
      'reminder_time': Timestamp.fromDate(reminderTime),
      'time': DateFormat('HH:mm').format(reminderTime),
      'date': DateFormat('yyyy-MM-dd').format(reminderTime),
      'repeat': repeat,
      'is_read': false,
      'is_notified': false,
      'updated_at': FieldValue.serverTimestamp(),
    };

    await FirebaseFirestore.instance
        .collection('reminders')
        .doc(id)
        .update(updateData);

    // Schedule notification immediately with exact time
    await _scheduleExactNotification(
      reminderId: id.hashCode.abs() % 2147483647,
      title: title,
      reminderTime: reminderTime,
      repeat: repeat,
    );

    return {
      'id': id,
      'title': title,
      'reminder_time': reminderTime,
      'time': DateFormat('HH:mm').format(reminderTime),
      'date': DateFormat('yyyy-MM-dd').format(reminderTime),
      'repeat': repeat,
      'is_read': false,
      'is_notified': false,
      'user_id': user.uid,
    };
  } catch (e) {
    print('Error updating reminder: $e');
    throw e;
  }
}

// Add this new method to FirebaseService
Future<void> _scheduleExactNotification({
  required int reminderId,
  required String title,
  required DateTime reminderTime,
  required String repeat,
}) async {
  try {
    final notificationService = NotificationService();
    
    // Convert to local timezone
    final scheduledTime = tz.TZDateTime.from(reminderTime, tz.local);
    final now = tz.TZDateTime.now(tz.local);
    
    print('🎯 Scheduling exact notification:');
    print('   - Reminder ID: $reminderId');
    print('   - Title: $title');
    print('   - Scheduled Time: $scheduledTime');
    print('   - Current Time: $now');
    print('   - Time Difference: ${scheduledTime.difference(now).inSeconds} seconds');
    
    // If the reminder time is in the past for one-time reminders, don't schedule
    if (repeat.toLowerCase() == 'never' && scheduledTime.isBefore(now)) {
      print('⏰ One-time reminder is in the past, not scheduling');
      return;
    }
    
    // For repeating reminders or future one-time reminders
    await notificationService.scheduleExactReminder(
      id: reminderId,
      title: title,
      body: 'Time to study: $title',
      scheduledTime: scheduledTime,
      repeat: repeat,
    );
    
    print('✅ Exact notification scheduled successfully!');
  } catch (e) {
    print('❌ Error scheduling exact notification: $e');
    // Fallback: Show immediate notification
    await NotificationService().showImmediateReminder(
      title: title,
      body: 'Time to study: $title',
    );
  }
}
Future<void> markReminderAsRead(String reminderId) async {
  try {
    await FirebaseFirestore.instance
        .collection('reminders')
        .doc(reminderId)
        .update({
      'is_read': true,
      'read_at': FieldValue.serverTimestamp(),
    });
    print('✅ Reminder $reminderId marked as read');
  } catch (e) {
    print('❌ Error marking reminder as read: $e');
    throw e;
  }
}

Future<void> markReminderAsNotified(String reminderId) async {
  try {
    await FirebaseFirestore.instance
        .collection('reminders')
        .doc(reminderId)
        .update({
      'is_notified': true,
      'notified_at': FieldValue.serverTimestamp(),
    });
  } catch (e) {
    print('Error marking reminder as notified: $e');
    throw e;
  }
}

Future<void> deleteReminder(String id) async {
  try {
    // Cancel notification first
    await NotificationService().cancelReminder(id.hashCode.abs() % 2147483647);
    
    // Then delete from Firebase
    await _firestore.collection('reminders').doc(id).delete();
  } catch (e) {
    print('Error deleting reminder: $e');
    throw e;
  }
}

  // Analytics and Dashboard
  Future<Map<String, dynamic>> getDashboardStats() async {
    final users = await getAllUsers();
    final activeUsers = users.where((user) => user['status'] == 1).length;

    // Get today's messages count
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todaySnapshot = await _firestore
        .collection(Constants.chatMessagesCollection)
        .where('created_at', isGreaterThanOrEqualTo: todayStart)
        .get();

    // Get pending flags count
    final flaggedSnapshot = await _firestore
        .collection(Constants.flaggedChatsCollection)
        .where('status', isEqualTo: 'pending')
        .get();

    return {
      'activeUsers': activeUsers,
      'todaysQuestions': todaySnapshot.size,
      'pendingReviews': flaggedSnapshot.size,
      'systemUptime': 99.5,
    };
  }

  Future<Map<String, dynamic>> getSystemUsageData(String timeRange) async {
    // Implementation for system usage data
    return {
      'totalUsers': 150,
      'activeUsers': 120,
      'totalQuestions': 4500,
      'systemUptime': 99.8,
    };
  }

  // Add these methods to your FirebaseService class
Future<void> handleBackgroundNotification(RemoteMessage message) async {
  print('Handling background notification: ${message.messageId}');
  
  // Show local notification when in background
  final NotificationService notificationService = NotificationService();
  await notificationService.showFlagNotification(
    userName: 'User',
    messagePreview: message.notification?.body ?? 'New flagged response',
    flagCount: 1,
  );
}

// Method to trigger FCM notification (this would call your Cloud Function)
Future<void> triggerFlagNotification({
  required String chatSessionId,
  required String messageText,
  required String incorrectPart,
}) async {
  try {
    final userId = await getCurrentUserId();
    final userProfile = await getUserProfile(userId!);
    final userName = userProfile?['full_name'] ?? 'User';

    // Call Cloud Function to send FCM notification
    await _firestore.collection('notifications').add({
      'type': 'flag',
      'title': 'New Flagged Response',
      'body': 'New flagged response from $userName',
      'data': {
        'chat_session_id': chatSessionId,
        'user_name': userName,
        'message_preview': messageText.length > 50 
            ? '${messageText.substring(0, 50)}...' 
            : messageText,
        'route': '/flag_response',
        'timestamp': FieldValue.serverTimestamp(),
      },
      'created_at': FieldValue.serverTimestamp(),
    });

    print('Flag notification triggered for admin');
  } catch (e) {
    print('Error triggering flag notification: $e');
    // Fallback to local notification
    final NotificationService notificationService = NotificationService();
    await notificationService.showFlagNotification(
      userName: 'User',
      messagePreview: messageText,
      flagCount: 1,
    );
  }
}


Future<String> createQuizSession({
  required String subject,
  required String topic,
  required int numberOfQuestions,
  required List<QuizQuestion> questions,
}) async {
  final userId = await getCurrentUserId();
  final docRef = await _firestore.collection(Constants.quizSessionsCollection).add({
    'subject': subject,
    'topic': topic,
    'numberOfQuestions': numberOfQuestions,
    'questions': questions.map((q) => q.toMap()).toList(),
    'user_id': userId,
    'score': 0,
    'isCompleted': false,
    'created_at': FieldValue.serverTimestamp(),
  });
  return docRef.id;
}

Future<List<QuizSession>> getQuizSessions() async {
  final userId = await getCurrentUserId();
  final snapshot = await _firestore
      .collection(Constants.quizSessionsCollection)
      .where('user_id', isEqualTo: userId)
      .orderBy('created_at', descending: true)
      .get();

  return snapshot.docs.map((doc) {
    final data = doc.data();
    return QuizSession.fromMap({
      'id': doc.id,
      ...data,
      'createdAt': data['created_at']?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch,
    });
  }).toList();
}



Future<void> deleteQuizSession(String sessionId) async {
  await _firestore
      .collection(Constants.quizSessionsCollection)
      .doc(sessionId)
      .delete();
}

Future<void> updateQuizSession({
  required String sessionId,
  required int score,
  required bool isCompleted,
  required List<QuizQuestion> questions,
}) async {
  await _firestore
      .collection(Constants.quizSessionsCollection)
      .doc(sessionId)
      .update({
    'score': score,
    'isCompleted': isCompleted,
    'questions': questions.map((q) => q.toMap()).toList(),
    'updated_at': FieldValue.serverTimestamp(),
  });
}



}
