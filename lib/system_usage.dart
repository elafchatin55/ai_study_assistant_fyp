import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';

class SystemUsageOverviewPage extends StatefulWidget {
  const SystemUsageOverviewPage({super.key});

  @override
  State<SystemUsageOverviewPage> createState() =>
      _SystemUsageOverviewPageState();
}

class _SystemUsageOverviewPageState extends State<SystemUsageOverviewPage> {
  List<Map<String, dynamic>> _usageStats = [];
  List<Map<String, dynamic>> _subjectStats = [];
  String _timeRange = 'weekly';
  bool _isLoading = true;
  final FirebaseService _firebaseService = FirebaseService();

  @override
  void initState() {
    super.initState();
    _loadSystemUsageData();
  }

  Future<void> _loadSystemUsageData() async {
    if (!mounted) return;
    try {
      if(mounted){
      setState(() {
        _isLoading = true;
      });

      }

      await _loadUsageStatistics();
      await _loadSubjectDistribution();
      if(mounted){
        
      setState(() {
        _isLoading = false;
      });
      }
    } catch (error) {
      print('Error loading system usage data: $error');
            if(mounted){
      setState(() {
        _isLoading = false;
      });
        
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load system usage data: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _loadUsageStatistics() async {
    if (!mounted) return;

    final now = DateTime.now();
    final List<Map<String, dynamic>> usageData = [];

    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final startOfDay = DateTime(date.year, date.month, date.day);
      final endOfDay = startOfDay.add(Duration(days: 1));
      final dayName = DateFormat('E').format(date);

      // Get users active on this day
      final activeUsers = await _getActiveUsersCount(startOfDay, endOfDay);

      // Get questions asked on this day
      final questionsCount = await _getQuestionsCount(startOfDay, endOfDay);

      usageData.add({
        'day': dayName,
        'users': activeUsers,
        'questions': questionsCount,
      });
    }
      if(mounted){
        
    setState(() {
      _usageStats = usageData;
    });
      }
  }

  Future<int> _getActiveUsersCount(DateTime startDate, DateTime endDate) async {
    try {
      final usersSnapshot = await _firebaseService.getAllUsers();

      // For this example, we'll count users who were created before the end date
      // In a real app, you might want to track user login activity
      final activeUsers = usersSnapshot.where((user) {
        final createdAt = user['created_at'] as DateTime;
        return createdAt.isBefore(endDate);
      }).length;

      return activeUsers;
    } catch (e) {
      print('Error getting active users count: $e');
      return 0;
    }
  }

  Future<int> _getQuestionsCount(DateTime startDate, DateTime endDate) async {
    try {
      final messagesSnapshot = await FirebaseFirestore.instance
          .collection(Constants.chatMessagesCollection)
          .where('created_at', isGreaterThanOrEqualTo: startDate)
          .where('created_at', isLessThan: endDate)
          .where('role', isEqualTo: 'user') // Only count user questions
          .get();

      return messagesSnapshot.size;
    } catch (e) {
      print('Error getting questions count: $e');
      return 0;
    }
  }

  Future<void> _loadSubjectDistribution() async {
    if (!mounted) return;

    try {
      final messagesSnapshot = await FirebaseFirestore.instance
          .collection(Constants.chatMessagesCollection)
          .where('subject', isNotEqualTo: null) // Only messages with subjects
          .get();

      final subjectCounts = <String, int>{};
      int totalQuestions = 0;

      for (final doc in messagesSnapshot.docs) {
        final data = doc.data();
        final subject = data['subject']?.toString() ?? 'Other';
        subjectCounts[subject] = (subjectCounts[subject] ?? 0) + 1;
        totalQuestions++;
      }

      // Convert to list and sort by count
      final subjectStatsList = subjectCounts.entries.map((entry) {
        final subject = entry.key;
        final count = entry.value;
        final percentage = totalQuestions > 0
            ? (count / totalQuestions * 100)
            : 0;

        // Calculate growth (mock for now - in real app, compare with previous period)
        final growth = _calculateSubjectGrowth(subject, count);

        return {'subject': subject, 'questions': count, 'growth': growth};
      }).toList();

      // Sort by question count descending
      // Sort by question count descending
      subjectStatsList.sort((a, b) {
        final aQuestions = a['questions'] as int? ?? 0;
        final bQuestions = b['questions'] as int? ?? 0;
        return bQuestions.compareTo(aQuestions);
      });

      // Take top 5 and group others
      final topSubjects = subjectStatsList.take(5).toList();
      if (subjectStatsList.length > 5) {
        final otherCount = subjectStatsList
            .sublist(5)
            .fold<int>(
              0,
              (sum, subject) =>
                  sum + ((subject['questions'] as int? ?? 0) as int),
            );

        final otherGrowthSum = subjectStatsList
            .sublist(5)
            .fold<double>(
              0.0,
              (sum, subject) =>
                  sum + ((subject['growth'] as double? ?? 0.0) as double),
            );

        final otherGrowth = subjectStatsList.length > 5
            ? otherGrowthSum / (subjectStatsList.length - 5)
            : 0.0;

        topSubjects.add({
          'subject': 'Other',
          'questions': otherCount,
          'growth': otherGrowth,
        });
      }
      if(mounted){
      setState(() {
        _subjectStats = topSubjects;
      });
        
      }
    } catch (e) {
      print('Error loading subject distribution: $e');
      // Fallback to mock data if there's an error
            if(mounted){
        
      
      setState(() {
        _subjectStats = [
          {'subject': 'Mathematics', 'questions': 2500, 'growth': 12.5},
          {'subject': 'Science', 'questions': 1800, 'growth': 8.2},
          {'subject': 'History', 'questions': 1200, 'growth': 5.7},
          {'subject': 'English', 'questions': 900, 'growth': 3.4},
          {'subject': 'Other', 'questions': 600, 'growth': 1.8},
        ];
      });
    }
    }
  }

  double _calculateSubjectGrowth(String subject, int currentCount) {
    // This is a simplified growth calculation
    // In a real app, you would compare with data from previous period
    final baseGrowthRates = {
      'Mathematics': 12.5,
      'Science': 8.2,
      'History': 5.7,
      'English': 3.4,
      'Physics': 15.2,
      'Chemistry': 9.8,
      'Biology': 7.3,
      'Computer Science': 18.6,
    };

    return baseGrowthRates[subject] ??
        (5.0 + (subject.hashCode % 10) / 2); // Random growth between 5-10%
  }

  Future<void> _refreshData() async {
    await _loadSystemUsageData();
  }

  void _changeTimeRange(String range) {
          if(mounted){
        
    setState(() {
      _timeRange = range;
    });
      }
    _loadSystemUsageData();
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
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: Constants.primaryColor,
                    size: 28,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
                Text(
                  'System Usage Overview',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Constants.primaryColor,
                  ),
                ),
              ],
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
                IconButton(
                  icon: Icon(
                    Icons.filter_list,
                    color: Constants.primaryColor,
                    size: 28,
                  ),
                  onPressed: _showTimeRangeDialog,
                ),
              ],
            ),
          ],
        ),
      ),
      body: _isLoading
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
                    _buildStatsOverview(),
                    SizedBox(height: 24),
                    _buildUsageChart(),
                    SizedBox(height: 24),
                    _buildSubjectDistribution(),
                    SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatsOverview() {
    final totalUsers = _usageStats.fold(
      0,
      (sum, day) => sum + (day['users'] as int),
    );
    final totalQuestions = _usageStats.fold(
      0,
      (sum, day) => sum + (day['questions'] as int),
    );

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            'Total Users',
            '$totalUsers',
            Icons.people_outline,
            Constants.primaryColor,
          ),
          _buildStatItem(
            'Total Questions',
            '$totalQuestions',
            Icons.question_answer_outlined,
            Constants.primaryColor,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Constants.primaryColor,
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Constants.secondaryTextColor),
        ),
      ],
    );
  }

  Widget _buildUsageChart() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
              Text(
                'Usage Trends',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Constants.primaryColor,
                ),
              ),
              Chip(
                label: Text(
                  _timeRange.toUpperCase(),
                  style: TextStyle(fontSize: 12),
                ),
                backgroundColor: Constants.primaryColor.withOpacity(0.1),
              ),
            ],
          ),
          SizedBox(height: 16),
          Container(height: 200, child: _buildBarChart()),
        ],
      ),
    );
  }

  Widget _buildBarChart() {
    if (_usageStats.isEmpty) {
      return Center(
        child: Text(
          'No data available',
          style: TextStyle(color: Constants.secondaryTextColor),
        ),
      );
    }

    final maxUsers = _usageStats
        .map((e) => e['users'] as int)
        .reduce((a, b) => a > b ? a : b);
    final maxQuestions = _usageStats
        .map((e) => e['questions'] as int)
        .reduce((a, b) => a > b ? a : b);
    final maxValue = maxUsers > maxQuestions ? maxUsers : maxQuestions;

    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: _usageStats.map((day) {
              final usersHeight = maxValue > 0
                  ? (day['users'] as int) / maxValue
                  : 0;
              final questionsHeight = maxValue > 0
                  ? (day['questions'] as int) / maxValue
                  : 0;

              return Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Container(
                              margin: EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: Constants.primaryColor.withOpacity(0.6),
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                              height: usersHeight * 100,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              margin: EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.6),
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                              height: questionsHeight * 100,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      day['day'],
                      style: TextStyle(
                        fontSize: 10,
                        color: Constants.secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 12,
              height: 12,
              color: Constants.primaryColor.withOpacity(0.6),
            ),
            SizedBox(width: 4),
            Text('Users', style: TextStyle(fontSize: 12)),
            SizedBox(width: 16),
            Container(
              width: 12,
              height: 12,
              color: Colors.blue.withOpacity(0.6),
            ),
            SizedBox(width: 4),
            Text('Questions', style: TextStyle(fontSize: 12)),
          ],
        ),
      ],
    );
  }

  Widget _buildSubjectDistribution() {
    if (_subjectStats.isEmpty) {
      return Container(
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
        child: Center(
          child: Text(
            'No subject data available',
            style: TextStyle(color: Constants.secondaryTextColor),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subject Distribution',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Constants.primaryColor,
            ),
          ),
          SizedBox(height: 16),
          Column(
            children: _subjectStats
                .map((subject) => _buildSubjectItem(subject))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectItem(Map<String, dynamic> subject) {
    final totalQuestions = _subjectStats.fold(
      0,
      (sum, s) => sum + (s['questions'] as int),
    );
    final percentage = totalQuestions > 0
        ? ((subject['questions'] as int) / totalQuestions * 100)
              .toStringAsFixed(1)
        : '0.0';

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              subject['subject'].toString(),
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            flex: 3,
            child: LinearProgressIndicator(
              value: totalQuestions > 0
                  ? (subject['questions'] as int) / totalQuestions
                  : 0,
              backgroundColor: Colors.grey[200],
              color: _getSubjectColor(subject['subject'].toString()),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '$percentage%',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                color: Constants.secondaryTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getSubjectColor(String subject) {
    final colors = [
      Constants.primaryColor,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red,
      Colors.teal,
    ];
    final index = _subjectStats.indexWhere((s) => s['subject'] == subject);
    return colors[index % colors.length];
  }

  void _showTimeRangeDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Select Time Range'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(
              title: Text('Daily'),
              value: 'daily',
              groupValue: _timeRange,
              onChanged: (value) => _changeTimeRange(value.toString()),
            ),
            RadioListTile(
              title: Text('Weekly'),
              value: 'weekly',
              groupValue: _timeRange,
              onChanged: (value) => _changeTimeRange(value.toString()),
            ),
            RadioListTile(
              title: Text('Monthly'),
              value: 'monthly',
              groupValue: _timeRange,
              onChanged: (value) => _changeTimeRange(value.toString()),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }
}
