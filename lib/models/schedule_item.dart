import 'package:flutter/material.dart';

class ScheduleItem {
  final String id;
  final String dayOfWeek;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String subject;
  final String description;
  final String? userId; // Add this field

  ScheduleItem({
    required this.id,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.subject,
    required this.description,
    this.userId,
  });

  factory ScheduleItem.fromMap(Map<String, dynamic> map) {
    // Parse time strings to TimeOfDay
    final startTimeParts = (map['start_time'] as String).split(':');
    final endTimeParts = (map['end_time'] as String).split(':');
    
    return ScheduleItem(
      id: map['id'] ?? '',
      dayOfWeek: map['day_of_week'] ?? '',
      startTime: TimeOfDay(
        hour: int.parse(startTimeParts[0]),
        minute: int.parse(startTimeParts[1]),
      ),
      endTime: TimeOfDay(
        hour: int.parse(endTimeParts[0]),
        minute: int.parse(endTimeParts[1]),
      ),
      subject: map['subject'] ?? '',
      description: map['description'] ?? '',
      userId: map['user_id'], // Add this
    );
  }
}