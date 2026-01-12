import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/models/schedule_item.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  List<ScheduleItem> _scheduleItems = [];
  bool _isLoading = true;
  String _selectedDay = 'Monday';

  final List<String> _daysOfWeek = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    _loadScheduleItems();
  }

  Future<void> _loadScheduleItems() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final items = await FirebaseService().getScheduleItems();
      setState(() {
        _scheduleItems = items;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error loading schedule: $e')));
    }
  }

  Future<void> _addScheduleItem() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AddEditScheduleDialog(),
    );

    if (result != null) {
      try {
        await FirebaseService().createScheduleItem(
          dayOfWeek: result['dayOfWeek'],
          startTime: result['startTime'],
          endTime: result['endTime'],
          subject: result['subject'],
          description: result['description'],
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Schedule item added successfully')),
        );
        _loadScheduleItems();
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error adding schedule: $e')));
      }
    }
  }

  Future<void> _editScheduleItem(ScheduleItem item) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AddEditScheduleDialog(item: item),
    );

    if (result != null) {
      try {
        await FirebaseService().updateScheduleItem(
          id: item.id,
          dayOfWeek: result['dayOfWeek'],
          startTime: result['startTime'],
          endTime: result['endTime'],
          subject: result['subject'],
          description: result['description'],
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Schedule item updated successfully')),
        );
        _loadScheduleItems();
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error updating schedule: $e')));
      }
    }
  }

  Future<void> _deleteScheduleItem(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirm Delete'),
        content: Text('Are you sure you want to delete this schedule item?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await FirebaseService().deleteScheduleItem(id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Schedule item deleted successfully')),
        );
        _loadScheduleItems();
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error deleting schedule: $e')));
      }
    }
  }

  List<ScheduleItem> _getTodaysItems() {
    final now = DateTime.now();
    final today = DateFormat('EEEE').format(now);
    return _scheduleItems.where((item) => item.dayOfWeek == today).toList();
  }

  List<ScheduleItem> _getItemsForDay(String day) {
    return _scheduleItems.where((item) => item.dayOfWeek == day).toList();
  }

  @override
  Widget build(BuildContext context) {
    final todaysItems = _getTodaysItems();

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
              'Study Schedule',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            IconButton(
              icon: Icon(Icons.add, color: Constants.primaryColor, size: 28),
              onPressed: _addScheduleItem,
            ),
          ],
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TabBar(
                      labelColor: Constants.primaryColor,
                      unselectedLabelColor: Constants.primaryColor,
                      tabs: [
                        Tab(child: Text('Today')),
                        Tab(child: Text('Weekly')),
                      ],
                    ),
                  ),
                  SizedBox(height: 16),
                  Expanded(
                    child: TabBarView(
                      children: [
                        SingleChildScrollView(
                          padding: EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Today\'s Schedule',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Constants.primaryColor,
                                ),
                              ),
                              SizedBox(height: 16),
                              if (todaysItems.isEmpty)
                                _buildEmptyState('No schedule for today')
                              else
                                Column(
                                  children: todaysItems
                                      .map((item) => _buildScheduleCard(item))
                                      .toList(),
                                ),
                            ],
                          ),
                        ),
                        SingleChildScrollView(
                          padding: EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Weekly Schedule',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Constants.primaryColor,
                                ),
                              ),
                              SizedBox(height: 16),
                              SizedBox(
                                height: 50,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _daysOfWeek.length,
                                  itemBuilder: (context, index) {
                                    final day = _daysOfWeek[index];
                                    return Container(
                                      margin: EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text(day.substring(0, 3)),
                                        selected: _selectedDay == day,
                                        onSelected: (selected) {
                                          setState(() {
                                            _selectedDay = day;
                                          });
                                        },
                                        selectedColor: Constants.primaryColor,
                                        labelStyle: TextStyle(
                                          color: _selectedDay == day
                                              ? Colors.white
                                              : Constants.primaryTextColor,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              SizedBox(height: 20),
                              Text(
                                _selectedDay,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 16),
                              _buildDaySchedule(_selectedDay),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildScheduleCard(ScheduleItem item) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${item.startTime.format(context)} - ${item.endTime.format(context)}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Constants.primaryColor,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.edit,
                        size: 20,
                        color: Constants.primaryColor,
                      ),
                      onPressed: () => _editScheduleItem(item),
                    ),
                    IconButton(
                      icon: Icon(Icons.delete, size: 20, color: Colors.red),
                      onPressed: () => _deleteScheduleItem(item.id),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              item.subject,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (item.description.isNotEmpty) SizedBox(height: 4),
            if (item.description.isNotEmpty)
              Text(
                item.description,
                style: TextStyle(
                  fontSize: 14,
                  color: Constants.secondaryTextColor,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDaySchedule(String day) {
    final dayItems = _getItemsForDay(day);

    if (dayItems.isEmpty) {
      return _buildEmptyState('No schedule for $day');
    }

    return Column(
      children: dayItems
          .map(
            (item) => Container(
              margin: EdgeInsets.only(bottom: 12),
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
                    width: 4,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Constants.primaryColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item.startTime.format(context)} - ${item.endTime.format(context)}',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 8),
                        Text(item.subject, style: TextStyle(fontSize: 16)),
                        if (item.description.isNotEmpty) SizedBox(height: 4),
                        if (item.description.isNotEmpty)
                          Text(
                            item.description,
                            style: TextStyle(
                              color: Constants.secondaryTextColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.edit,
                          size: 18,
                          color: Constants.primaryColor,
                        ),
                        onPressed: () => _editScheduleItem(item),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete, size: 18, color: Colors.red),
                        onPressed: () => _deleteScheduleItem(item.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildEmptyState(String message) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            Icons.calendar_today,
            size: 50,
            color: Constants.secondaryTextColor,
          ),
          SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(fontSize: 16, color: Constants.secondaryTextColor),
          ),
          SizedBox(height: 8),
          Text(
            'Tap the + button to add schedule items',
            textAlign: TextAlign.center,
            style: TextStyle(color: Constants.secondaryTextColor),
          ),
        ],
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
          currentIndex: 3,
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

class AddEditScheduleDialog extends StatefulWidget {
  final ScheduleItem? item;
  const AddEditScheduleDialog({this.item, super.key});

  @override
  State<AddEditScheduleDialog> createState() => _AddEditScheduleDialogState();
}

class _AddEditScheduleDialogState extends State<AddEditScheduleDialog> {
  final _formKey = GlobalKey<FormState>();
  late String _dayOfWeek;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late String _subject;
  late String _description;

  final List<String> _daysOfWeek = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.item != null) {
      _dayOfWeek = widget.item!.dayOfWeek;
      _startTime = widget.item!.startTime;
      _endTime = widget.item!.endTime;
      _subject = widget.item!.subject;
      _description = widget.item!.description;
    } else {
      _dayOfWeek = 'Monday';
      _startTime = TimeOfDay(hour: 9, minute: 0);
      _endTime = TimeOfDay(hour: 10, minute: 0);
      _subject = '';
      _description = '';
    }
  }

  Future<void> _selectStartTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null) {
      setState(() {
        _startTime = picked;
        if (_endTime.hour < picked.hour ||
            (_endTime.hour == picked.hour &&
                _endTime.minute <= picked.minute)) {
          _endTime = TimeOfDay(hour: picked.hour + 1, minute: picked.minute);
        }
      });
    }
  }

  Future<void> _selectEndTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
    );
    if (picked != null) {
      if (picked.hour > _startTime.hour ||
          (picked.hour == _startTime.hour &&
              picked.minute > _startTime.minute)) {
        setState(() {
          _endTime = picked;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('End time must be after start time')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Constants.whiteColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.item == null ? 'Add Schedule Item' : 'Edit Schedule Item',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            SizedBox(height: 20),
            Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: _dayOfWeek,
                    items: _daysOfWeek.map((String day) {
                      return DropdownMenuItem<String>(
                        value: day,
                        child: Text(day),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _dayOfWeek = newValue!;
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Day of Week',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ListTile(
                          title: Text('Start Time'),
                          subtitle: Text(_startTime.format(context)),
                          onTap: () => _selectStartTime(context),
                        ),
                      ),
                      Expanded(
                        child: ListTile(
                          title: Text('End Time'),
                          subtitle: Text(_endTime.format(context)),
                          onTap: () => _selectEndTime(context),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    initialValue: _subject,
                    decoration: InputDecoration(
                      labelText: 'Subject',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty)
                        return 'Please enter a subject';
                      return null;
                    },
                    onChanged: (value) => _subject = value,
                  ),
                  SizedBox(height: 16),
                  TextFormField(
                    initialValue: _description,
                    decoration: InputDecoration(
                      labelText: 'Description (optional)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => _description = value,
                  ),
                ],
              ),
            ),
            SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: Constants.primaryColor),
                    ),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Constants.primaryColor,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        final result = {
                          'dayOfWeek': _dayOfWeek,
                          'startTime': _startTime,
                          'endTime': _endTime,
                          'subject': _subject,
                          'description': _description,
                        };
                        Navigator.of(context).pop(result);
                      }
                    },
                    child: Text(
                      'Save',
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
}
