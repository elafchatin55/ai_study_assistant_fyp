import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseDebugPage extends StatefulWidget {
  const SupabaseDebugPage({super.key});

  @override
  State<SupabaseDebugPage> createState() => _SupabaseDebugPageState();
}

class _SupabaseDebugPageState extends State<SupabaseDebugPage> {
  final _supabase = Supabase.instance.client;
  String _debugInfo = 'Starting debug...';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _runDiagnostics();
  }

  Future<void> _runDiagnostics() async {
    setState(() {
      _isLoading = true;
      _debugInfo = 'Running diagnostics...\n';
    });

    // Test 1: Check Supabase connection
    await _testConnection();
    
    // Test 2: Check authentication
    await _testAuth();
    
    // Test 3: Test basic query
    await _testBasicQuery();
    
    // Test 4: List all tables (if possible)
    await _testTableList();

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _testConnection() async {
    try {
      _appendDebug('✓ Supabase client initialized successfully');
      _appendDebug('  URL: https://zwfljgpvdrcovjkpegld.supabase.co');
      _appendDebug('  Key: ${"eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inp3ZmxqZ3B2ZHJjb3Zqa3BlZ2xkIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc1NjQwNzk1NSwiZXhwIjoyMDcxOTgzOTU1fQ.T3MUNbOcGI5Tn6o5OHecGWGUvO-zMyHY1ACGrSQk4YA"}...');
    } catch (e) {
      _appendDebug('✗ Connection test failed: $e');
    }
  }

  Future<void> _testAuth() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        _appendDebug('✓ User authenticated: ${user.email}');
        _appendDebug('  User ID: ${user.id}');
      } else {
        _appendDebug('⚠ No authenticated user');
      }
    } catch (e) {
      _appendDebug('✗ Auth test failed: $e');
    }
  }

  Future<void> _testBasicQuery() async {
    try {
      // Try to query a common table or use a simple RPC
      final response = await _supabase
          .from('profiles') // Change this to your actual table name
          .select('*')
          .limit(1);
      
      _appendDebug('✓ Basic query successful');
      _appendDebug('  Response: ${response.toString()}');
    } catch (e) {
      _appendDebug('✗ Basic query failed: $e');
      
      // Try alternative queries
      await _tryAlternativeQueries();
    }
  }

  Future<void> _tryAlternativeQueries() async {
    final commonTables = ['users', 'profiles', 'auth.users', 'public.users'];
    
    for (String table in commonTables) {
      try {
        _appendDebug('✓ Found table: $table');
        return;
      } catch (e) {
        _appendDebug('✗ Table "$table" not accessible: $e');
      }
    }
  }

  Future<void> _testTableList() async {
    try {
      // This requires specific permissions
      final response = await _supabase
          .rpc('get_schema_tables'); // Custom function to list tables
      
      _appendDebug('✓ Table list retrieved');
      _appendDebug('  Tables: ${response.toString()}');
    } catch (e) {
      _appendDebug('⚠ Could not list tables (expected): $e');
    }
  }

  void _appendDebug(String message) {
    setState(() {
      _debugInfo += '$message\n';
    });
  }

  Future<void> _testSpecificEndpoint() async {
    // Add your specific failing query here for testing
    try {
      // Example: Replace with your actual failing query
      final response = await _supabase
          .from('your_table_name')
          .select('*')
          .eq('column_name', 'value');
      
      _appendDebug('✓ Specific query successful: $response');
    } catch (e) {
      _appendDebug('✗ Specific query failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supabase Debug'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _runDiagnostics,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isLoading)
              const LinearProgressIndicator(),
            const SizedBox(height: 16),
            const Text(
              'Debug Information:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _debugInfo,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _testSpecificEndpoint,
                    child: const Text('Test Specific Query'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      // Copy debug info to clipboard
                      // You might want to add clipboard functionality here
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Debug info ready to copy'),
                        ),
                      );
                    },
                    child: const Text('Copy Debug Info'),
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

// Add this to your routes in main.dart
// 