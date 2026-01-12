import 'dart:async';

import 'package:ai_study_assistant/notification_manager.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/auth_service.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => DashboardPageState();
}

class DashboardPageState extends State<DashboardPage> {
  final FirebaseService _firebaseService = FirebaseService();
  final AuthService _authService = AuthService();
  final NotificationManager _notificationManager = NotificationManager();
  StreamSubscription<QuerySnapshot>? _flagsSubscription;

  int activeUsersCount = 0;
  int todaysQuestionsCount = 0;
  int pendingReviewsCount = 0;
  double systemUptime = 0.0;
  bool isLoading = true;
  Map<String, dynamic>? _userProfile;
  int _unreadFlagsCount = 0;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _loadDashboardData();
    _setupFlagsListener();
    _initializeNotificationManager();
  }

  void _initializeNotificationManager() {
    _notificationManager.initialize(
      onNotificationTapCallback: () {
        _navigateToFlagResponse();
      },
    );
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

  Future<void> _loadDashboardData() async {
    try {
      final stats = await _firebaseService.getDashboardStats();
      final flagsCount = await _firebaseService.getPendingFlagsCount();

      setState(() {
        activeUsersCount = stats['activeUsers'] ?? 0;
        todaysQuestionsCount = stats['todaysQuestions'] ?? 0;
        pendingReviewsCount = flagsCount;
        systemUptime = stats['systemUptime'] ?? 99.5;
        isLoading = false;
      });
    } catch (error) {
      print('Error loading dashboard data: $error');
      setState(() {
        isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load dashboard data: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _refreshData() async {
    setState(() {
      isLoading = true;
    });
    await _loadDashboardData();
  }

  void _navigateToFlagResponse() {
    // Mark flags as read when navigating
    _markFlagsAsRead();
    Navigator.pushNamed(context, '/flag_response');
  }

  void _setupFlagsListener() {
    _flagsSubscription = _firebaseService.getFlaggedChatsStream().listen(
      (QuerySnapshot snapshot) {
        final newCount = snapshot.size;
        final unreadCount = snapshot.docs
            .where((doc) => doc['is_read'] == false)
            .length;

        setState(() {
          pendingReviewsCount = newCount;
          _unreadFlagsCount = unreadCount;
        });

        // Show notification for new flags
        if (newCount > pendingReviewsCount) {
          _showNewFlagNotification(newCount - pendingReviewsCount);
        }
      },
      onError: (error) {
        print('Error in flags listener: $error');
      },
    );
  }

  void _showNewFlagNotification(int newCount) {
    _notificationManager.notificationService.showFlagNotification(
      userName: 'User',
      messagePreview: 'New flagged responses available',
      flagCount: newCount,
    );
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
          onPressed: _showNotifications,
        ),
        if (_unreadFlagsCount > 0)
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
                _unreadFlagsCount > 9 ? '9+' : _unreadFlagsCount.toString(),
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

  void _showNotifications() {
    // Mark flags as read when notification icon is clicked
    _markFlagsAsRead();

    // Navigate to flag response page
    Navigator.pushNamed(context, '/flag_response');
  }

  Future<void> _markFlagsAsRead() async {
    // Implement logic to mark flags as read in Firestore
    setState(() {
      _unreadFlagsCount = 0;
    });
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
              _userProfile?['full_name'] ?? 'Admin',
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
                _userProfile?['role']?.toUpperCase() ?? 'ADMIN',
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
                    onPressed: () => {Navigator.pop(modalContext), _logout()},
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

  @override
  void dispose() {
    _flagsSubscription?.cancel();
    _notificationManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Admin Dashboard',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.refresh,
                    color: Constants.primaryColor,
                    size: 28,
                  ),
                  onPressed: _refreshData,
                ),
                // IconButton(
                //   icon: Icon(
                //     Icons.notifications_none,
                //     color: Constants.primaryColor,
                //     size: 28,
                //   ),
                //   onPressed: () {},
                // ),
                _buildNotificationIcon(),
                IconButton(
                  icon: Icon(
                    Icons.person_outline_rounded,
                    color: Constants.primaryColor,
                    size: 28,
                  ),
                  onPressed: _showUserProfile,
                ),
              ],
            ),
          ],
        ),
      ),
      body: isLoading
          ? Center(
              child: CircularProgressIndicator(color: Constants.primaryColor),
            )
          : RefreshIndicator(
              onRefresh: _refreshData,
              color: Constants.primaryColor,
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Constants.primaryColor.withOpacity(0.8),
                            Constants.primaryColor,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Constants.primaryColor.withOpacity(0.2),
                            blurRadius: 10,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.admin_panel_settings,
                            size: 40,
                            color: Colors.white,
                          ),
                          SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'AI Study Assistant',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Admin Dashboard - ${DateTime.now().toString().split(' ')[0]}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 24),
                    Text(
                      'System Overview',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Constants.primaryColor,
                      ),
                    ),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            activeUsersCount.toString(),
                            'Active Users',
                            Icons.people_outline,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            todaysQuestionsCount.toString(),
                            'Today\'s Questions',
                            Icons.question_answer,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            '${systemUptime.toStringAsFixed(1)}%',
                            'System Uptime',
                            Icons.timer,
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            pendingReviewsCount.toString(),
                            'Pending Reviews',
                            Icons.flag_outlined,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 24),
                    Text(
                      'Quick Actions',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Constants.primaryColor,
                      ),
                    ),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildQuickActionCard(
                            'View Users',
                            Icons.people,
                            Constants.primaryColor,
                            () {
                              Navigator.pushNamed(context, '/user_management');
                            },
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: _buildQuickActionCard(
                            'Check Flags',
                            Icons.flag,
                            Colors.orange,
                            () {
                              Navigator.pushNamed(context, '/flag_response');
                            },
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildQuickActionCard(
                            'Analytics',
                            Icons.analytics,
                            Colors.green,
                            () {
                              Navigator.pushNamed(context, '/system_usage');
                            },
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 24),
                    Text(
                      'Admin Features',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Constants.primaryColor,
                      ),
                    ),
                    SizedBox(height: 16),
                    _buildFeatureCard(
                      'System Usage Overview',
                      Icons.insert_chart_outlined_rounded,
                      'View system analytics and usage statistics',
                      () {
                        Navigator.pushNamed(context, '/system_usage');
                      },
                    ),
                    SizedBox(height: 16),
                    _buildFeatureCard(
                      'Response Flags',
                      Icons.flag_outlined,
                      'Review and respond to user flags',
                      () {
                        Navigator.pushNamed(context, '/flag_response');
                      },
                    ),
                    SizedBox(height: 16),
                    _buildFeatureCard(
                      'User Management',
                      Icons.people_outline,
                      'Manage all users and permissions',
                      () {
                        Navigator.pushNamed(context, '/user_management');
                      },
                    ),
                    SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatCard(String value, String label, IconData icon) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Constants.primaryColor.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Constants.primaryColor, size: 20),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Constants.primaryColor,
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: Constants.secondaryTextColor),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionCard(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureCard(
    String title,
    IconData icon,
    String description,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Constants.primaryColor.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Constants.primaryColor, size: 24),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Constants.primaryColor,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Constants.secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: Constants.primaryColor,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
