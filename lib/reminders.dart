import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';
import 'package:ai_study_assistant/services/notification_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  String? _repeatValue = 'Never';
  List<Map<String, dynamic>> _reminders = [];
  bool _isLoading = false;
  String? _editingId;

  final FirebaseService _firebaseService = FirebaseService();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _initializeTimeZones();
    _fetchReminders();
  }

  void _initializeTimeZones() {
    try {
      tz.initializeTimeZones();
      print('✅ Timezones initialized successfully');
    } catch (e) {
      print('❌ Error initializing timezones: $e');
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Notification ID generator - ensures IDs are within 32-bit range
  int _generateNotificationId(String reminderId) {
    return reminderId.hashCode.abs() % 2147483647; // Max 32-bit integer
  }

  Future<void> _fetchReminders() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final reminders = await _firebaseService.getReminders();

      // Reschedule all notifications (in case app was reinstalled)
      for (final reminder in reminders) {
        try {
          await _scheduleNotification(
            id: _generateNotificationId(reminder['id'] ?? ''),
            title: reminder['title']?.toString() ?? 'Reminder',
            time: reminder['time']?.toString() ?? '09:00',
            repeat: reminder['repeat']?.toString() ?? 'Never',
          );
        } catch (e) {
          print('Error rescheduling reminder ${reminder['id']}: $e');
        }
      }

      setState(() {
        _reminders = reminders;
        _isLoading = false;
      });
    } catch (e) {
      print('Error fetching reminders: $e');
      setState(() {
        _isLoading = false;
      });
      _showErrorSnackBar('Failed to load reminders: ${e.toString()}');
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            dialogBackgroundColor: Colors.blue[50],
            colorScheme: ColorScheme.light(
              primary: Constants.primaryColor,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  void _startEditing(Map<String, dynamic> reminder) {
    final reminderTime = reminder['reminder_time'] is Timestamp
        ? (reminder['reminder_time'] as Timestamp).toDate()
        : DateTime.parse(
            reminder['reminder_time']?.toString() ?? DateTime.now().toString(),
          );

    setState(() {
      _editingId = reminder['id'];
      _titleController.text = reminder['title']?.toString() ?? '';
      _selectedDate = reminderTime;
      _selectedTime = TimeOfDay.fromDateTime(reminderTime);
      _dateController.text = DateFormat('yyyy-MM-dd').format(reminderTime);
      _timeController.text = DateFormat('HH:mm').format(reminderTime);
      _repeatValue = reminder['repeat']?.toString() ?? 'Never';
    });
  }

  void _cancelEditing() {
    setState(() {
      _editingId = null;
      _titleController.clear();
      _dateController.clear();
      _timeController.clear();
      _selectedDate = null;
      _selectedTime = null;
      _repeatValue = 'Never';
    });
  }

  Future<void> _saveReminder() async {
    if (_titleController.text.isEmpty ||
        _selectedDate == null ||
        _selectedTime == null) {
      _showWarningSnackBar('Please fill all fields');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Combine date and time
      final reminderDateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      String? reminderId;
      if (_editingId != null) {
        // Update existing reminder
        reminderId = _editingId!;
        await _firebaseService.updateReminder(
          id: reminderId,
          title: _titleController.text,
          reminderTime: reminderDateTime, // Pass DateTime instead of string
          repeat: _repeatValue ?? 'Never',
        );
      } else {
        // Create new reminder
        final result = await _firebaseService.createReminder(
          title: _titleController.text,
          reminderTime: reminderDateTime, // Pass DateTime instead of string
          repeat: _repeatValue ?? 'Never',
        );
        reminderId = result['id'];
      }

      _cancelEditing();
      await _fetchReminders();
      _showSuccessSnackBar('✅ Reminder set successfully!');
    } catch (e) {
      print('❌ Error saving reminder: $e');
      _showErrorSnackBar('Failed to save reminder: ${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

Future<void> _scheduleNotification({
  required int id,
  required String title,
  required String time,
  required String repeat,
}) async {
  try {
    final notificationService = NotificationService();
    final timeOfDay = _parseTimeString(time);
    final now = DateTime.now();

    // Create scheduled time for today
    var scheduledDateTime = DateTime(
      now.year,
      now.month,
      now.day,
      timeOfDay.hour,
      timeOfDay.minute,
    );

    // For one-time reminders, if time has passed today, schedule for tomorrow
    if (repeat.toLowerCase() == 'never' && scheduledDateTime.isBefore(now)) {
      scheduledDateTime = scheduledDateTime.add(Duration(days: 1));
    }

    // Convert to timezone
    final scheduledTime = tz.TZDateTime.from(scheduledDateTime, tz.local);

    print('🎯 Simplified scheduling:');
    print('   - ID: $id');
    print('   - Title: $title');
    print('   - Scheduled: $scheduledTime');
    print('   - Repeat: $repeat');

    await notificationService.scheduleExactReminder(
      id: id,
      title: title,
      body: _createNotificationBody(title, time, repeat),
      scheduledTime: scheduledTime,
      repeat: repeat,
    );

    print('✅ Notification scheduled successfully!');
  } catch (e) {
    print('❌ Error scheduling notification: $e');
    // Immediate fallback
    await NotificationService().showImmediateReminder(
      title: title,
      body: 'Time to study: $title',
    );
  }
}

  // Helper method to create a proper notification body
  String _createNotificationBody(String title, String time, String repeat) {
    String repeatText = '';

    switch (repeat.toLowerCase()) {
      case 'daily':
        repeatText = 'Daily';
        break;
      case 'weekly':
        repeatText = 'Weekly';
        break;
      case 'monthly':
        repeatText = 'Monthly';
        break;
      case 'never':
      default:
        repeatText = 'One-time';
        break;
    }

    return 'Time to $title - $repeatText reminder at $time';
  }

  TimeOfDay _parseTimeString(String timeStr) {
    try {
      if (timeStr.contains('AM') || timeStr.contains('PM')) {
        // Handle 12-hour format (e.g., "9:00 AM")
        final format = DateFormat('h:mm a');
        final dateTime = format.parse(timeStr);
        return TimeOfDay.fromDateTime(dateTime);
      } else {
        // Handle 24-hour format (e.g., "09:00")
        final parts = timeStr.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        return TimeOfDay(hour: hour, minute: minute);
      }
    } catch (e) {
      print('Error parsing time: $e');
      return TimeOfDay.now(); // Fallback to current time
    }
  }

  List<int> _getDaysFromRepeat(String repeat, [int currentWeekday = 1]) {
    switch (repeat.toLowerCase()) {
      case 'daily':
        return [1, 2, 3, 4, 5, 6, 7]; // All days
      case 'weekly':
        return [currentWeekday]; // Same weekday each week
      case 'monthly':
        return [DateTime.now().day]; // Same day each month
      case 'never':
      default:
        return [currentWeekday]; // One-time
    }
  }

  Future<void> _deleteReminder(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Delete Reminder?'),
        content: Text(
          'This will cancel all scheduled notifications for this reminder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      // Cancel notification first
      await NotificationService().cancelReminder(_generateNotificationId(id));

      // Then delete from Firebase
      await _firebaseService.deleteReminder(id);

      if (_editingId == id) {
        _cancelEditing();
      }

      await _fetchReminders();

      _showSuccessSnackBar('✅ Reminder deleted successfully');
    } catch (e) {
      print('❌ Error deleting reminder: $e');
      _showErrorSnackBar('Failed to delete reminder: ${e.toString()}');
    }
  }

  Future<bool> _checkNotificationPermission() async {
    final status = await Permission.notification.status;
    if (!status.isGranted) {
      final result = await Permission.notification.request();
      return result.isGranted;
    }
    return true;
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: Theme.of(context).copyWith(
            dialogBackgroundColor: Colors.blue[50],
            colorScheme: ColorScheme.light(
              primary: Constants.primaryColor,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedTime = picked;
        _timeController.text = picked.format(context);
      });
    }
  }

  // Helper methods for snackbars
  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Constants.greenColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showWarningSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildTestSection() {
    return Card(
      margin: EdgeInsets.all(16),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Debug & Test',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Current Time: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: Icon(Icons.notification_important),
                    label: Text('Test Now'),
                    onPressed: () async {
                      await NotificationService().showTestNotification();
                      _showSuccessSnackBar('Test notification sent!');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: Icon(Icons.schedule),
                    label: Text('Test in 5s'),
                    onPressed: () async {
                      final notificationService = NotificationService();
                      final scheduledTime = tz.TZDateTime.now(
                        tz.local,
                      ).add(Duration(seconds: 5));

                      // Use a safe notification ID for testing
                      final testId =
                          DateTime.now().millisecondsSinceEpoch % 1000000;

                      await notificationService.notificationsPlugin.zonedSchedule(
                        testId,
                        'Test Scheduled Reminder',
                        'This is a test reminder scheduled for 5 seconds from now',
                        scheduledTime,
                        NotificationDetails(
                          android: AndroidNotificationDetails(
                            'reminder_channel',
                            'Study Reminders',
                            channelDescription:
                                'Channel for study reminder notifications',
                            importance: Importance.max,
                            priority: Priority.high,
                          ),
                          iOS: DarwinNotificationDetails(),
                        ),
                        uiLocalNotificationDateInterpretation:
                            UILocalNotificationDateInterpretation.absoluteTime,
                      );

                      _showSuccessSnackBar(
                        'Test reminder scheduled for 5 seconds from now!',
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            ElevatedButton.icon(
              icon: Icon(Icons.list),
              label: Text('Show Pending Notifications'),
              onPressed: () async {
                final pendingNotifications = await NotificationService()
                    .getPendingNotifications();
                _showPendingNotificationsDialog(pendingNotifications);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                minimumSize: Size(double.infinity, 48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPendingNotificationsDialog(
    List<PendingNotificationRequest> notifications,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Pending Notifications (${notifications.length})'),
        content: notifications.isEmpty
            ? Text('No pending notifications')
            : Container(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: notifications.length,
                  itemBuilder: (context, index) {
                    final notification = notifications[index];
                    return ListTile(
                      title: Text(notification.title ?? 'No Title'),
                      subtitle: Text(notification.body ?? 'No Body'),
                      trailing: Text('ID: ${notification.id}'),
                    );
                  },
                ),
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

Widget _buildReminderItem(Map<String, dynamic> reminder) {
  // Safe parsing of reminder_time with null checks
  DateTime reminderTime;
  try {
    if (reminder['reminder_time'] is Timestamp) {
      reminderTime = (reminder['reminder_time'] as Timestamp).toDate();
    } else if (reminder['reminder_time'] is String) {
      reminderTime = DateTime.parse(reminder['reminder_time']!);
    } else if (reminder['reminder_time'] != null) {
      // If it's already a DateTime or other type
      reminderTime = reminder['reminder_time'];
    } else {
      // Fallback to created_at or current time
      reminderTime = reminder['created_at']?.toDate() ?? DateTime.now();
    }
  } catch (e) {
    print('Error parsing reminder time: $e');
    reminderTime = DateTime.now(); // Fallback to current time
  }

  final isRead = reminder['is_read'] ?? false;
  String timeDisplay;

  try {
    timeDisplay = DateFormat('MMM dd, yyyy - HH:mm').format(reminderTime);
  } catch (e) {
    timeDisplay = 'Invalid date';
  }

  return Container(
    margin: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
      ],
    ),
    child: ListTile(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isRead
              ? Colors.grey[400]
              : Constants.primaryColor.withOpacity(0.2),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.notifications,
          color: isRead ? Colors.white : Constants.primaryColor,
        ),
      ),
      title: Text(
        reminder['title']?.toString() ?? 'Untitled',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
          color: isRead ? Colors.grey : Colors.black,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 4),
          Text('Time: $timeDisplay', style: TextStyle(fontSize: 12)),
          SizedBox(height: 2),
          Text(
            'Repeat: ${reminder['repeat'] ?? 'Never'}',
            style: TextStyle(fontSize: 12),
          ),
          if (isRead)
            Text(
              'Read',
              style: TextStyle(
                fontSize: 11,
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Edit button
          IconButton(
            icon: Icon(
              Icons.edit,
              size: 20,
              color: Constants.primaryColor,
            ),
            onPressed: () => _startEditing(reminder),
          ),
          if (!isRead)
            IconButton(
              icon: Icon(
                Icons.mark_email_read,
                size: 20,
                color: Constants.primaryColor,
              ),
              onPressed: () =>
                  _markReminderAsRead(reminder['id']?.toString() ?? ''),
            ),
          IconButton(
            icon: Icon(Icons.delete, size: 20, color: Colors.red),
            onPressed: () =>
                _deleteReminder(reminder['id']?.toString() ?? ''),
          ),
        ],
      ),
      onTap: () => _startEditing(reminder), // Allow tapping the whole item to edit
    ),
  );
}

  Future<void> _markReminderAsRead(String reminderId) async {
    try {
      await _firebaseService.markReminderAsRead(reminderId);
      await _fetchReminders();
      _showSuccessSnackBar('Reminder marked as read');
    } catch (e) {
      _showErrorSnackBar('Error marking reminder as read');
    }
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
            IconButton(
              icon: Icon(
                Icons.arrow_back,
                color: Constants.primaryColor,
                size: 28,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            Text(
              'Reminders',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.notifications_active,
                color: Constants.primaryColor,
                size: 28,
              ),
              onPressed: () {},
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Reminder Form Card
          Container(
            padding: EdgeInsets.all(16),
            margin: EdgeInsets.all(16),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _editingId != null ? 'Edit Reminder' : 'Create New Reminder',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Constants.primaryColor,
                  ),
                ),
                SizedBox(height: 16),
                TextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    labelText: 'Reminder Title',
                    hintText: 'e.g., Study Math, Read Chapter 5',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Constants.primaryColor,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 16),
                TextField(
                  controller: _dateController,
                  readOnly: true,
                  onTap: () => _selectDate(context),
                  decoration: InputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    labelText: 'Date',
                    hintText: 'Tap to select date',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Constants.primaryColor,
                        width: 2,
                      ),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        Icons.calendar_month,
                        color: Constants.primaryColor,
                      ),
                      onPressed: () => _selectDate(context),
                    ),
                  ),
                ),
                SizedBox(height: 16),
                TextField(
                  controller: _timeController,
                  readOnly: true,
                  onTap: () => _selectTime(context),
                  decoration: InputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    labelText: 'Time',
                    hintText: 'Tap to select time',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Constants.primaryColor,
                        width: 2,
                      ),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        Icons.access_time,
                        color: Constants.primaryColor,
                      ),
                      onPressed: () => _selectTime(context),
                    ),
                  ),
                ),

                SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _repeatValue,
                  items: ["Never", "Daily", "Weekly", "Monthly"].map((option) {
                    return DropdownMenuItem<String>(
                      value: option,
                      child: Text(option),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => _repeatValue = value),
                  decoration: InputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    labelText: 'Repeat',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Constants.primaryColor,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Constants.primaryColor,
                          padding: EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isLoading ? null : _saveReminder,
                        child: _isLoading
                            ? SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : Text(
                                _editingId != null
                                    ? 'Update Reminder'
                                    : 'Set Reminder',
                                style: TextStyle(color: Colors.white),
                              ),
                      ),
                    ),
                    if (_editingId != null) SizedBox(width: 12),
                    if (_editingId != null)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey,
                          padding: EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isLoading ? null : _cancelEditing,
                        child: Text(
                          'Cancel',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Test Section
          // _buildTestSection(),

          // Reminders List Header
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Your Reminders',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Constants.primaryColor,
                  ),
                ),
                if (_reminders.isNotEmpty)
                  Text(
                    '${_reminders.length} ${_reminders.length == 1 ? 'reminder' : 'reminders'}',
                    style: TextStyle(color: Constants.secondaryTextColor),
                  ),
              ],
            ),
          ),
          SizedBox(height: 16),

          // Reminders List
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Constants.primaryColor,
                      ),
                    ),
                  )
                : _reminders.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.notifications_off,
                          size: 64,
                          color: Constants.secondaryTextColor,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No reminders yet',
                          style: TextStyle(
                            fontSize: 16,
                            color: Constants.secondaryTextColor,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Create your first reminder to get started',
                          style: TextStyle(color: Constants.secondaryTextColor),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.only(bottom: 16),
                    itemCount: _reminders.length,
                    itemBuilder: (context, index) {
                      final reminder = _reminders[index];
                      return _buildReminderItem(reminder); // Use the new method
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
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
          currentIndex: 1,
          onTap: (index) {
            if (index == 0)
              Navigator.pop(context);
            else if (index == 1)
              Navigator.pushNamed(context, '/reminders');
            else if (index == 2)
              Navigator.pushNamed(context, '/ask_answer_chat');
            else if (index == 3)
              Navigator.pushNamed(context, '/schedule');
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
              icon: Icon(Icons.notifications_none),
              activeIcon: Icon(Icons.notifications_active),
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
