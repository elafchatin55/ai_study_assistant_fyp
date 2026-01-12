import 'dart:async';
import 'package:ai_study_assistant/notification_manager.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/auth_service.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';
import 'package:ai_study_assistant/services/notification_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final FirebaseService _firebaseService = FirebaseService();
  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();
  final NotificationManager _notificationManager = NotificationManager();
  final Connectivity _connectivity = Connectivity();

  StreamSubscription<ConnectivityResult>? _connectivitySubscription;
  StreamSubscription<RemoteMessage>? _foregroundMessageSubscription;

  bool _isOnline = true;
  Map<String, dynamic>? _userProfile;
  int _unreadNotifications = 0;
  List<Map<String, dynamic>> _reminders = [];
  List<PendingNotificationRequest> _pendingNotifications = [];

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _initConnectivity();
    _initializeNotifications();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
    _checkNotificationPermissions();
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _foregroundMessageSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeNotifications() async {
    // Initialize notification manager
    await _notificationManager.initialize(
      onNotificationTapCallback: _handleNotificationTap,
    );

    // Listen for foreground FCM messages
    _foregroundMessageSubscription = _notificationService
        .foregroundMessageStream
        .listen((RemoteMessage message) {
          _handleForegroundMessage(message);
        });

    // Load initial notifications
    await _loadPendingNotifications();
  }

  void _handleNotificationTap() {
    // Mark all notifications as read when user opens the dialog
    _markAllNotificationsAsRead();
    _showNotificationsDialog(_reminders);
  }

  Future<void> _markAllNotificationsAsRead() async {
    try {
      final reminders = await _firebaseService.getReminders();
      for (final reminder in reminders) {
        if (!reminder['is_read']) {
          await _firebaseService.markReminderAsRead(reminder['id']);
        }
      }
      // Refresh the notification count
      await _loadPendingNotifications();
    } catch (e) {
      print('Error marking notifications as read: $e');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    // Update notification count when new message arrives
    _loadPendingNotifications();

    // Show a snackbar for new notifications
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'New notification: ${message.notification?.title ?? "New message"}',
          ),
          backgroundColor: Constants.primaryColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _initConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      print('Could not check connectivity status: $e');
    }
  }

  Future<void> _updateConnectionStatus(ConnectivityResult result) async {
    setState(() {
      _isOnline = result != ConnectivityResult.none;
    });
  }

  Future<void> _checkNotificationPermissions() async {
    final status = await Permission.notification.status;
    if (!status.isGranted) {
      final result = await Permission.notification.request();
      if (result.isGranted) {
        print('Notification permission granted');
      } else {
        print('Notification permission denied');
      }
    }
  }

  Future<void> _loadUserProfile() async {
    try {
      final profile = await _authService.getCurrentUserProfile();
      setState(() {
        _userProfile = profile;
      });
    } catch (e) {
      print('Error loading profile: $e');
    }
  }

  Future<void> _loadPendingNotifications() async {
    try {
      final reminders = await _firebaseService.getReminders();
      final unreadReminders = reminders
          .where(
            (reminder) =>
                !reminder['is_read'] &&
                reminder['reminder_time'].isBefore(DateTime.now()),
          )
          .toList();

      setState(() {
        _reminders = reminders;
        _unreadNotifications = unreadReminders.length;
      });
    } catch (e) {
      print('Error loading reminders: $e');
    }
  }

  Future<void> _logout() async {
    try {
      await _authService.logout();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      }
    } catch (e) {
      print('Error logging out: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Logout failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showUserProfile() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
        ),
        padding: EdgeInsets.only(
          top: 20,
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            SizedBox(height: 20),
            CircleAvatar(
              radius: 40,
              backgroundColor: Constants.primaryColor,
              child: Icon(Icons.person, size: 40, color: Colors.white),
            ),
            SizedBox(height: 16),
            Text(
              _userProfile?['full_name'] ?? 'User',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            SizedBox(height: 8),
            Text(
              _userProfile?['email'] ?? 'N/A',
              style: TextStyle(color: Constants.secondaryTextColor),
            ),
            SizedBox(height: 8),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Constants.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _userProfile?['role']?.toUpperCase() ?? 'STUDENT',
                style: TextStyle(
                  color: Constants.primaryColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(height: 24),
            Divider(),
            SizedBox(height: 16),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(
                    _isOnline ? Icons.wifi : Icons.wifi_off,
                    color: _isOnline ? Colors.green : Colors.red,
                    size: 16,
                  ),
                  SizedBox(width: 8),
                  Text(
                    _isOnline ? 'Online' : 'Offline',
                    style: TextStyle(
                      color: _isOnline ? Colors.green : Colors.red,
                      fontSize: 12,
                    ),
                  ),
                  Spacer(),
                  Icon(
                    Icons.notifications,
                    color: Constants.primaryColor,
                    size: 16,
                  ),
                  SizedBox(width: 8),
                  Text(
                    '$_unreadNotifications notifications',
                    style: TextStyle(
                      color: Constants.primaryColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: Text(
                      'Close',
                      style: TextStyle(color: Constants.primaryColor),
                    ),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: _isOnline
                        ? () => {Navigator.pop(modalContext), _logout()}
                        : null,
                    child: Text(
                      'Logout',
                      style: TextStyle(color: Constants.whiteColor),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationsDialog(List<Map<String, dynamic>> reminders) {
    // Filter to show only unread reminders
    final unreadReminders = reminders
        .where(
          (reminder) =>
              !reminder['is_read'] &&
              reminder['reminder_time'].isBefore(DateTime.now()),
        )
        .toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Row(
          children: [
            Icon(Icons.notifications_active, color: Constants.primaryColor),
            SizedBox(width: 4),
            Text('Reminders', style: TextStyle(fontSize: 18)),
          ],
        ),
        content: unreadReminders.isEmpty
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_off,
                    size: 50,
                    color: Colors.grey[400],
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No reminders',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              )
            : SizedBox(
                height: 250,
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: unreadReminders.length,
                  itemBuilder: (context, index) => Card(
                    margin: EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: Icon(Icons.alarm, color: Constants.primaryColor),
                      title: Text(
                        unreadReminders[index]['title'] ?? 'No title',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text('Time: ${unreadReminders[index]['time']}'),
                      trailing: IconButton(
                        icon: Icon(Icons.clear, size: 20, color: Colors.red),
                        onPressed: () async {
                          // Mark as read instead of deleting
                          await _firebaseService.markReminderAsRead(
                            unreadReminders[index]['id'],
                          );
                          await _loadPendingNotifications(); // Refresh list
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Reminder marked as read'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: TextStyle(color: Constants.primaryColor),
            ),
          ),
          if (unreadReminders.isNotEmpty)
            TextButton(
              onPressed: () async {
                // Mark all as read instead of deleting
                for (final reminder in unreadReminders) {
                  await _firebaseService.markReminderAsRead(reminder['id']);
                }
                await _loadPendingNotifications();
                Navigator.pop(context);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('All reminders marked as read'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: Text(
                'Mark All as Read',
                style: TextStyle(color: Constants.primaryColor),
              ),
            ),
        ],
      ),
    );
  }

  void _fetchAndShowNotifications() async {
    try {
      await _loadPendingNotifications();
      if (mounted) {
        _showNotificationsDialog(_reminders);
      }
    } catch (e) {
      print('Error fetching notifications: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load notifications'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _testNotification() async {
    try {
      await _notificationService.showTestNotification();
      await _loadPendingNotifications(); // Refresh count

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Test notification sent!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send test notification: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildNotificationIcon() {
    return Stack(
      children: [
        IconButton(
          icon: Icon(
            Icons.notifications_none,
            color: Constants.primaryColor,
            size: 28,
          ),
          onPressed: _fetchAndShowNotifications,
        ),
        if (_unreadNotifications > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                _unreadNotifications > 9
                    ? '9+'
                    : _unreadNotifications.toString(),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hello, ${_userProfile?['full_name']?.split(' ')[0] ?? 'Student'}!',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Constants.primaryColor,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Ready to boost your learning?',
                              style: TextStyle(
                                fontSize: 14,
                                color: Constants.secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            _isOnline ? Icons.wifi : Icons.wifi_off,
                            color: _isOnline ? Colors.green : Colors.red,
                            size: 20,
                          ),
                          SizedBox(width: 12),
                          _buildNotificationIcon(),
                          GestureDetector(
                            onTap: _showUserProfile,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Constants.primaryColor,
                                    Constants.primaryColor.withOpacity(0.7),
                                  ],
                                ),
                              ),
                              child: Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    _isOnline
                        ? 'Connected to internet'
                        : 'No internet connection',
                    style: TextStyle(
                      fontSize: 12,
                      color: _isOnline ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.width * 0.05),

                    _buildFeatureCard(
                      'Get Reminders',
                      Icons.notifications_active_rounded,
                      'Set study reminders and never miss a session',
                      Constants.primaryColor,
                      () => Navigator.pushNamed(context, '/reminders'),
                    ),
                    SizedBox(height: MediaQuery.of(context).size.width * 0.05),
                    _buildFeatureCard(
                      'Ask and Answer',
                      Icons.chat_bubble_outline_rounded,
                      'Get answers to your questions from our AI assistant',
                      Constants.primaryColor,
                      _isOnline
                          ? () =>
                                Navigator.pushNamed(context, '/ask_answer_chat')
                          : () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Internet required for AI assistant',
                                  ),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            },
                    ),
                    SizedBox(height: MediaQuery.of(context).size.width * 0.05),
                    _buildFeatureCard(
                      'Study Schedule',
                      Icons.calendar_today_rounded,
                      'Plan your study sessions and track your progress',
                      Constants.primaryColor,
                      () => Navigator.pushNamed(context, '/schedule'),
                    ),
                    SizedBox(height: MediaQuery.of(context).size.width * 0.05),

                    _buildFeatureCard(
                      'Generate Quiz',
                      Icons.quiz_rounded,
                      'Create AI-powered quizzes and test your knowledge',
                      Constants.primaryColor,
                      _isOnline
                          ? () =>
                                Navigator.pushNamed(context, '/quiz_generator')
                          : () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Internet required for quiz generation',
                                  ),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                            },
                    ),
                    // Test Notification Button (for development)
                    // if (!Constants.isProduction) // Add this to your constants
                    // SizedBox(height: MediaQuery.of(context).size.width * 0.05),
                    // if (!Constants.isProduction)
                    // _buildFeatureCard(
                    //   'Test Notification',
                    //   Icons.notification_important,
                    //   'Send a test notification to check the system',
                    //   Colors.orange,
                    //   _testNotification,
                    // ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildFeatureCard(
    String title,
    IconData icon,
    String description,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(MediaQuery.of(context).size.width * 0.05),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(
            MediaQuery.of(context).size.width * 0.05,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(MediaQuery.of(context).size.width * 0.03),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: color,
                size: MediaQuery.of(context).size.width * 0.06,
              ),
            ),
            SizedBox(width: MediaQuery.of(context).size.width * 0.05),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.width * 0.045,
                      fontWeight: FontWeight.bold,
                      color: Constants.primaryTextColor,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.width * 0.035,
                      color: Constants.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: Constants.primaryColor,
              size: MediaQuery.of(context).size.width * 0.05,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 10, spreadRadius: -5),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        child: BottomNavigationBar(
          currentIndex: 0,
          onTap: (index) {
            if (index == 0) {
              // Home - already here
            } else if (index == 1) {
              Navigator.pushNamed(context, '/reminders');
            } else if (index == 2) {
              if (_isOnline) {
                Navigator.pushNamed(context, '/ask_answer_chat');
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Internet required for AI assistant'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            } else if (index == 3) {
              Navigator.pushNamed(context, '/schedule');
            }
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: Constants.primaryColor,
          unselectedItemColor: Constants.secondaryTextColor,
          items: [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Stack(
                children: [
                  Icon(Icons.notifications_none),
                  if (_unreadNotifications > 0)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: EdgeInsets.all(1),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        constraints: BoxConstraints(
                          minWidth: 12,
                          minHeight: 12,
                        ),
                        child: Text(
                          _unreadNotifications > 9
                              ? '9+'
                              : _unreadNotifications.toString(),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              activeIcon: Stack(
                children: [
                  Icon(Icons.notifications_active),
                  if (_unreadNotifications > 0)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: EdgeInsets.all(1),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        constraints: BoxConstraints(
                          minWidth: 12,
                          minHeight: 12,
                        ),
                        child: Text(
                          _unreadNotifications > 9
                              ? '9+'
                              : _unreadNotifications.toString(),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              label: 'Reminders',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline),
              activeIcon: Icon(Icons.chat),
              label: 'Ask AI',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today),
              activeIcon: Icon(Icons.calendar_view_day),
              label: 'Schedule',
            ),
          ],
        ),
      ),
    );
  }
}
