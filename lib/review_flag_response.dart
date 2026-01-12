import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';

class ReviewFlaggedResponsesPage extends StatefulWidget {
  const ReviewFlaggedResponsesPage({super.key});

  @override
  State<ReviewFlaggedResponsesPage> createState() => _ReviewFlaggedResponsesPageState();
}

class _ReviewFlaggedResponsesPageState extends State<ReviewFlaggedResponsesPage> {
  List<Map<String, dynamic>> _flaggedResponses = [];
  String _filterStatus = 'all';
  bool _isLoading = true;
  bool _isRefreshing = false;

  final FirebaseService _firebaseService = FirebaseService();

  @override
  void initState() {
    super.initState();
    _loadFlaggedResponses();
  }

  Future<void> _loadFlaggedResponses() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final flaggedChats = await _firebaseService.getFlaggedChats();
      
      final List<Map<String, dynamic>> transformedData = [];

      for (var flag in flaggedChats) {
        try {
          transformedData.add({
            'id': flag['id'].toString(),
            'flag_id': flag['id'],
            'chat_session_id': flag['chat_session_id'],
            'user_id': flag['user_id'],
            'question': _extractQuestionFromMessage(flag['message_text'] ?? ''),
            'response': flag['message_text'] ?? 'No message content',
            'subject': 'General',
            'timestamp': _formatTimestamp(flag['created_at']),
            'flagCount': 1,
            'reason': flag['incorrect_part'] ?? 'Incorrect information',
            'status': flag['status'] ?? 'pending',
            'resolved_at': flag['resolved_at'],
            'user_name': 'User ${flag['user_id']?.toString().substring(0, 8) ?? 'Unknown'}',
            'user_email': '',
            'chat_session_title': 'Chat Session',
            'message_created_at': flag['created_at'],
          });
        } catch (e) {
          print('Error processing flag ${flag['id']}: $e');
          transformedData.add({
            'id': flag['id'].toString(),
            'flag_id': flag['id'],
            'chat_session_id': flag['chat_session_id'],
            'user_id': flag['user_id'],
            'question': 'Unable to extract question',
            'response': flag['message_text'] ?? 'Error loading content',
            'subject': 'General',
            'timestamp': _formatTimestamp(flag['created_at']),
            'flagCount': 1,
            'reason': flag['incorrect_part'] ?? 'Incorrect information',
            'status': flag['status'] ?? 'pending',
            'resolved_at': null,
            'user_name': 'Unknown User',
            'user_email': '',
            'chat_session_title': 'Unknown Session',
            'message_created_at': flag['created_at'],
          });
        }
      }

      setState(() {
        _flaggedResponses = transformedData;
        _isLoading = false;
        _isRefreshing = false;
      });
    } catch (error) {
      print('Error loading flagged responses: $error');
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load flagged responses: ${error.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _extractQuestionFromMessage(String message) {
    if (message.length > 100) {
      return 'User query (see full response)';
    }
    return message;
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'Unknown time';

    try {
      final dateTime = timestamp is DateTime ? timestamp : DateTime.parse(timestamp.toString());
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inMinutes < 60) {
        return '${difference.inMinutes} minutes ago';
      } else if (difference.inHours < 24) {
        return '${difference.inHours} hours ago';
      } else if (difference.inDays < 30) {
        return '${difference.inDays} days ago';
      } else {
        return '${(difference.inDays / 30).floor()} months ago';
      }
    } catch (e) {
      return 'Unknown time';
    }
  }

  Future<void> _approveResponse(String id) async {
    try {
      final flag = _flaggedResponses.firstWhere((r) => r['id'] == id);
      final flagId = flag['flag_id'] ?? flag['id'];

      await _firebaseService.updateFlaggedChat(flagId: flagId, status: 'approved');

      setState(() {
        final responseToUpdate = _flaggedResponses.firstWhere((r) => r['id'] == id);
        responseToUpdate['status'] = 'approved';
        responseToUpdate['resolved_at'] = DateTime.now();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Response approved successfully'), backgroundColor: Colors.green),
      );
    } catch (error) {
      print('Error approving response: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to approve response: $error'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _rejectResponse(String id) async {
    try {
      final flag = _flaggedResponses.firstWhere((r) => r['id'] == id);
      final flagId = flag['flag_id'] ?? flag['id'];

      await _firebaseService.updateFlaggedChat(flagId: flagId, status: 'rejected');

      setState(() {
        final responseToUpdate = _flaggedResponses.firstWhere((r) => r['id'] == id);
        responseToUpdate['status'] = 'rejected';
        responseToUpdate['resolved_at'] = DateTime.now();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Response rejected successfully'), backgroundColor: Colors.red),
      );
    } catch (error) {
      print('Error rejecting response: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to reject response: $error'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _deleteResponse(String id) async {
    try {
      final flag = _flaggedResponses.firstWhere((r) => r['id'] == id);
      final flagId = flag['flag_id'] ?? flag['id'];

      await _firebaseService.deleteFlaggedChat(flagId);

      setState(() {
        _flaggedResponses.removeWhere((r) => r['id'] == id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Flag deleted successfully'), backgroundColor: Colors.orange),
      );
    } catch (error) {
      print('Error deleting flag: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete flag: $error'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _refreshData() async {
    setState(() {
      _isRefreshing = true;
    });
    await _loadFlaggedResponses();
  }

  List<Map<String, dynamic>> get _filteredResponses {
    if (_filterStatus == 'all') {
      return _flaggedResponses;
    }
    return _flaggedResponses.where((r) => r['status'] == _filterStatus).toList();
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
              icon: Icon(Icons.arrow_back, color: Constants.primaryColor, size: 28),
              onPressed: () => Navigator.pop(context),
            ),
            Text(
              'Flagged Responses',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.refresh, color: Constants.primaryColor, size: 28),
                  onPressed: _refreshData,
                ),
                IconButton(
                  icon: Icon(Icons.filter_list, color: Constants.primaryColor, size: 28),
                  onPressed: _showFilterDialog,
                ),
              ],
            ),
          ],
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Constants.primaryColor))
          : RefreshIndicator(
              onRefresh: _refreshData,
              color: Constants.primaryColor,
              child: Column(
                children: [
                  Container(
                    padding: EdgeInsets.all(16),
                    margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                          'Pending',
                          _flaggedResponses.where((r) => r['status'] == 'pending').length.toString(),
                          Colors.orange,
                          () => setState(() => _filterStatus = "pending"),
                        ),
                        _buildStatItem(
                          'Approved',
                          _flaggedResponses.where((r) => r['status'] == 'approved').length.toString(),
                          Constants.greenColor,
                          () => setState(() => _filterStatus = "approved"),
                        ),
                        _buildStatItem(
                          'Rejected',
                          _flaggedResponses.where((r) => r['status'] == 'rejected').length.toString(),
                          Constants.redColor,
                          () => setState(() => _filterStatus = "rejected"),
                        ),
                        _buildStatItem(
                          'Total',
                          _flaggedResponses.length.toString(),
                          Constants.primaryColor,
                          () => setState(() => _filterStatus = "all"),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _filteredResponses.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.flag_outlined, size: 64, color: Constants.secondaryTextColor),
                                SizedBox(height: 16),
                                Text(
                                  _filterStatus == 'all' ? 'No flagged responses' : 'No ${_filterStatus} responses',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Constants.secondaryTextColor),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  _filterStatus == 'all' ? 'All responses have been reviewed' : 'No ${_filterStatus} responses found',
                                  style: TextStyle(color: Constants.secondaryTextColor),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: EdgeInsets.all(16),
                            itemCount: _filteredResponses.length,
                            itemBuilder: (context, index) {
                              final response = _filteredResponses[index];
                              return _buildResponseCard(response);
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
            ),
          ),
          SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: Constants.secondaryTextColor)),
        ],
      ),
    );
  }

  Widget _buildResponseCard(Map<String, dynamic> response) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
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
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _getStatusColor(response['status']).withOpacity(0.1),
              borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getStatusColor(response['status']),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _getStatusText(response['status']),
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(response['subject'], style: TextStyle(fontWeight: FontWeight.bold, color: Constants.primaryColor)),
                  ],
                ),
                Row(
                  children: [
                    Icon(Icons.flag, color: Colors.red, size: 16),
                    SizedBox(width: 4),
                    Text('${response['flagCount']}', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.person, size: 14, color: Constants.secondaryTextColor),
                    SizedBox(width: 4),
                    Text(
                      '${response['user_name']} (${response['user_email']})',
                      style: TextStyle(fontSize: 12, color: Constants.secondaryTextColor),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text('Session: ${response['chat_session_title']}', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Constants.secondaryTextColor)),
                SizedBox(height: 12),
                Text('Question:', style: TextStyle(fontWeight: FontWeight.bold, color: Constants.primaryColor)),
                SizedBox(height: 4),
                Text(response['question'], style: TextStyle(color: Constants.primaryTextColor)),
                SizedBox(height: 12),
                Text('Response:', style: TextStyle(fontWeight: FontWeight.bold, color: Constants.primaryColor)),
                SizedBox(height: 4),
                Text(response['response'], style: TextStyle(color: Constants.primaryTextColor)),
                SizedBox(height: 12),
                Text('Flag Reason:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                SizedBox(height: 4),
                Text(response['reason'], style: TextStyle(color: Colors.red)),
                SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.access_time, size: 14, color: Constants.secondaryTextColor),
                    SizedBox(width: 4),
                    Text(response['timestamp'], style: TextStyle(fontSize: 12, color: Constants.secondaryTextColor)),
                  ],
                ),
              ],
            ),
          ),
          if (response['status'] == 'pending')
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: Icon(Icons.check, size: 18),
                      label: Text('Approve'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.green, side: BorderSide(color: Colors.green)),
                      onPressed: () => _approveResponse(response['id']),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: Icon(Icons.close, size: 18),
                      label: Text('Reject'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: BorderSide(color: Colors.red)),
                      onPressed: () => _rejectResponse(response['id']),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: Icon(Icons.delete, size: 18),
                      label: Text('Delete'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.orange, side: BorderSide(color: Colors.orange)),
                      onPressed: () => _deleteResponse(response['id']),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return Colors.orange;
      case 'approved': return Colors.green;
      case 'rejected': return Colors.red;
      case 'reviewed': return Colors.blue;
      default: return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'pending': return 'PENDING REVIEW';
      case 'approved': return 'APPROVED';
      case 'rejected': return 'REJECTED';
      case 'reviewed': return 'REVIEWED';
      default: return 'UNKNOWN';
    }
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Filter Responses'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(
              title: Text('All Responses'),
              value: 'all',
              groupValue: _filterStatus,
              onChanged: (value) {
                setState(() => _filterStatus = value.toString());
                Navigator.pop(context);
              },
            ),
            RadioListTile(
              title: Text('Pending Review'),
              value: 'pending',
              groupValue: _filterStatus,
              onChanged: (value) {
                setState(() => _filterStatus = value.toString());
                Navigator.pop(context);
              },
            ),
            RadioListTile(
              title: Text('Approved Review'),
              value: 'approved',
              groupValue: _filterStatus,
              onChanged: (value) {
                setState(() => _filterStatus = value.toString());
                Navigator.pop(context);
              },
            ),
            RadioListTile(
              title: Text('Rejected Review'),
              value: 'rejected',
              groupValue: _filterStatus,
              onChanged: (value) {
                setState(() => _filterStatus = value.toString());
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}