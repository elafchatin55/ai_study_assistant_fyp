import 'dart:io';
import 'package:flutter/material.dart';
import 'package:ai_study_assistant/utils/constants.dart';

class NetworkDiagnosticPage extends StatefulWidget {
  const NetworkDiagnosticPage({super.key});

  @override
  State<NetworkDiagnosticPage> createState() => _NetworkDiagnosticPageState();
}

class _NetworkDiagnosticPageState extends State<NetworkDiagnosticPage> {
  bool _isTesting = false;
  String _diagnosticResult = '';
  bool _hasNetworkIssue = false;

  @override
  void initState() {
    super.initState();
    _runDiagnostics();
  }

  Future<void> _runDiagnostics() async {
    setState(() {
      _isTesting = true;
      _diagnosticResult = 'Running network diagnostics...\n';
    });

    // Test 1: Check internet connectivity
    _diagnosticResult += '\n1. Testing internet connectivity...';
    setState(() {});
    
    bool hasInternet = await _checkInternetConnectivity();
    if (!hasInternet) {
      _diagnosticResult += 'FAILED\n   No internet connection detected';
      _hasNetworkIssue = true;
      setState(() {});
      return;
    }
    _diagnosticResult += 'PASSED\n';

    // Test 2: Check DNS resolution
    _diagnosticResult += '2. Testing DNS resolution...';
    setState(() {});
    
    bool dnsWorking = await _testDnsResolution();
    if (!dnsWorking) {
      _diagnosticResult += 'FAILED\n   Cannot resolve Supabase hostname';
      _hasNetworkIssue = true;
      setState(() {});
      return;
    }
    _diagnosticResult += 'PASSED\n';

    // Test 3: Check Supabase URL accessibility
    _diagnosticResult += '3. Testing Supabase URL accessibility...';
    setState(() {});
    
    bool supabaseAccessible = await _testSupabaseAccess();
    if (!supabaseAccessible) {
      _diagnosticResult += 'FAILED\n   Cannot reach Supabase servers';
      _hasNetworkIssue = true;
      setState(() {});
      return;
    }
    _diagnosticResult += 'PASSED\n';

    _diagnosticResult += '\nAll tests passed! Your network connection appears to be working correctly.';
    setState(() {
      _isTesting = false;
    });
  }

  Future<bool> _checkInternetConnectivity() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    }
  }

  Future<bool> _testDnsResolution() async {
    try {
      final result = await InternetAddress.lookup('zwfljgpvdrcovjkpegld.supabase.co');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    }
  }

  Future<bool> _testSupabaseAccess() async {
    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse('https://zwfljgpvdrcovjkpegld.supabase.co'));
      final response = await request.close();
      return response.statusCode < 400;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Network Diagnostics'),
        backgroundColor: Constants.primaryColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Network Connection Diagnostic',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  _diagnosticResult,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_hasNetworkIssue) ...[
              const Text(
                'Troubleshooting Tips:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              const Text('• Check your internet connection'),
              const Text('• Try switching between WiFi and mobile data'),
              const Text('• Restart your router/modem'),
              const Text('• Check if the Supabase service is down'),
              const SizedBox(height: 16),
            ],
            if (_isTesting)
              const LinearProgressIndicator()
            else
              ElevatedButton(
                onPressed: _runDiagnostics,
                child: const Text('Run Diagnostics Again'),
              ),
          ],
        ),
      ),
    );
  }
}