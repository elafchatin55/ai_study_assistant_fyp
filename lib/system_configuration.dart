import 'package:ai_study_assistant/utils/constants.dart';
import 'package:flutter/material.dart';

class SystemConfigurationPage extends StatefulWidget {
  const SystemConfigurationPage({super.key});

  @override
  State<SystemConfigurationPage> createState() => _SystemConfigurationPageState();
}

class _SystemConfigurationPageState extends State<SystemConfigurationPage> {
  // AI Model Settings
  String _selectedModel = 'gemini-2.0-flash';
  double _temperature = 0.7;
  int _maxTokens = 1024;
  bool _enableSafeSearch = true;

  // System Settings
  bool _autoUpdates = true;
  bool _maintenanceMode = false;
  bool _enableAnalytics = true;
  bool _enableErrorReporting = true;

  // Content Moderation
  bool _autoModeration = true;
  bool _profanityFilter = true;
  bool _contentReview = false;
  int _moderationThreshold = 3;

  // Notification Settings
  bool _emailNotifications = true;
  bool _pushNotifications = false;
  bool _systemAlerts = true;
  bool _usageReports = true;

  // Backup Settings
  String _backupFrequency = 'daily';
  bool _autoBackup = true;
  int _retentionDays = 30;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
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
              onPressed: () {
                Navigator.pop(context);
              },
            ),
            Text(
              'System Configuration',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.save,
                color: Constants.primaryColor,
                size: 28,
              ),
              onPressed: _saveSettings,
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // AI Model Configuration
            _buildSectionHeader('AI Model Settings', Icons.smart_toy),
            _buildModelConfiguration(),

            SizedBox(height: 24),

            // System Settings
            _buildSectionHeader('System Settings', Icons.settings),
            _buildSystemSettings(),

            SizedBox(height: 24),

            // Content Moderation
            _buildSectionHeader('Content Moderation', Icons.shield),
            _buildContentModeration(),

            SizedBox(height: 24),

            // Notifications
            _buildSectionHeader('Notifications', Icons.notifications),
            _buildNotificationSettings(),

            SizedBox(height: 24),

            // Backup & Maintenance
            _buildSectionHeader('Backup & Maintenance', Icons.backup),
            _buildBackupSettings(),

            SizedBox(height: 24),

            // Action Buttons
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Constants.primaryColor, size: 24),
        SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Constants.primaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildModelConfiguration() {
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
      child: Column(
        children: [
          _buildDropdownSetting(
            'AI Model',
            _selectedModel,
            ['gemini-2.0-flash', 'gemini-pro', 'gemini-ultra', 'custom-model'],
            (value) => setState(() => _selectedModel = value!),
          ),
          SizedBox(height: 16),
          _buildSliderSetting(
            'Temperature',
            _temperature,
            0.0,
            1.0,
            (value) => setState(() => _temperature = value),
            valueLabel: _temperature.toStringAsFixed(1),
          ),
          SizedBox(height: 16),
          _buildSliderSetting(
            'Max Tokens',
            _maxTokens.toDouble(),
            256,
            2048,
            (value) => setState(() => _maxTokens = value.toInt()),
            valueLabel: _maxTokens.toString(),
            divisions: 8,
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Safe Search',
            _enableSafeSearch,
            (value) => setState(() => _enableSafeSearch = value),
          ),
        ],
      ),
    );
  }

  Widget _buildSystemSettings() {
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
      child: Column(
        children: [
          _buildSwitchSetting(
            'Auto Updates',
            _autoUpdates,
            (value) => setState(() => _autoUpdates = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Maintenance Mode',
            _maintenanceMode,
            (value) => setState(() => _maintenanceMode = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Enable Analytics',
            _enableAnalytics,
            (value) => setState(() => _enableAnalytics = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Error Reporting',
            _enableErrorReporting,
            (value) => setState(() => _enableErrorReporting = value),
          ),
        ],
      ),
    );
  }

  Widget _buildContentModeration() {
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
      child: Column(
        children: [
          _buildSwitchSetting(
            'Auto Moderation',
            _autoModeration,
            (value) => setState(() => _autoModeration = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Profanity Filter',
            _profanityFilter,
            (value) => setState(() => _profanityFilter = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Content Review',
            _contentReview,
            (value) => setState(() => _contentReview = value),
          ),
          SizedBox(height: 16),
          _buildSliderSetting(
            'Moderation Threshold',
            _moderationThreshold.toDouble(),
            1,
            10,
            (value) => setState(() => _moderationThreshold = value.toInt()),
            valueLabel: '$_moderationThreshold flags',
            divisions: 9,
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationSettings() {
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
      child: Column(
        children: [
          _buildSwitchSetting(
            'Email Notifications',
            _emailNotifications,
            (value) => setState(() => _emailNotifications = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Push Notifications',
            _pushNotifications,
            (value) => setState(() => _pushNotifications = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'System Alerts',
            _systemAlerts,
            (value) => setState(() => _systemAlerts = value),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Usage Reports',
            _usageReports,
            (value) => setState(() => _usageReports = value),
          ),
        ],
      ),
    );
  }

  Widget _buildBackupSettings() {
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
      child: Column(
        children: [
          _buildDropdownSetting(
            'Backup Frequency',
            _backupFrequency,
            ['hourly', 'daily', 'weekly', 'monthly'],
            (value) => setState(() => _backupFrequency = value!),
          ),
          SizedBox(height: 16),
          _buildSwitchSetting(
            'Auto Backup',
            _autoBackup,
            (value) => setState(() => _autoBackup = value),
          ),
          SizedBox(height: 16),
          _buildSliderSetting(
            'Retention Period',
            _retentionDays.toDouble(),
            7,
            365,
            (value) => setState(() => _retentionDays = value.toInt()),
            valueLabel: '$_retentionDays days',
            divisions: 12,
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownSetting(String label, String value, List<String> options, ValueChanged<String?> onChanged) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w500,
          ),
        ),
        DropdownButton<String>(
          value: value,
          onChanged: onChanged,
          items: options.map((String option) {
            return DropdownMenuItem<String>(
              value: option,
              child: Text(option),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSwitchSetting(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w500,
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: Constants.primaryColor,
        ),
      ],
    );
  }

  Widget _buildSliderSetting(String label, double value, double min, double max, ValueChanged<double> onChanged, {required String valueLabel, int? divisions}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              valueLabel,
              style: TextStyle(
                color: Constants.primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
          activeColor: Constants.primaryColor,
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _resetToDefaults,
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: BorderSide(color: Constants.primaryColor),
            ),
            child: Text(
              'Reset to Defaults',
              style: TextStyle(color: Constants.primaryColor),
            ),
          ),
        ),
        SizedBox(width: 16),
        Expanded(
          child: ElevatedButton(
            onPressed: _saveSettings,
            style: ElevatedButton.styleFrom(
              backgroundColor: Constants.primaryColor,
              padding: EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Save Changes',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  void _saveSettings() {
    // Here you would typically save the settings to your backend or local storage
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Settings saved successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _resetToDefaults() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset to Defaults?'),
        content: Text('Are you sure you want to reset all settings to their default values?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                // Reset all settings to defaults
                _selectedModel = 'gemini-2.0-flash';
                _temperature = 0.7;
                _maxTokens = 1024;
                _enableSafeSearch = true;
                _autoUpdates = true;
                _maintenanceMode = false;
                _enableAnalytics = true;
                _enableErrorReporting = true;
                _autoModeration = true;
                _profanityFilter = true;
                _contentReview = false;
                _moderationThreshold = 3;
                _emailNotifications = true;
                _pushNotifications = false;
                _systemAlerts = true;
                _usageReports = true;
                _backupFrequency = 'daily';
                _autoBackup = true;
                _retentionDays = 30;
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Settings reset to defaults'),
                  backgroundColor: Colors.orange,
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: Text('Reset'),
          ),
        ],
      ),
    );
  }
}