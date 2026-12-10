import 'package:flutter/material.dart';
import 'qa_http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'login_screen.dart';
import 'app_theme.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _studentCount = 0;
  int _teacherCount = 0;
  bool _isStatsLoading = false;

  String get baseUrl => http.baseUrl;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    setState(() => _isStatsLoading = true);
    try {
      final response = await http.get(Uri.parse("$baseUrl/get_admin_stats.php"));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _studentCount = int.parse(data['students'].toString());
          _teacherCount = int.parse(data['teachers'].toString());
        });
      }
    } catch (e) {
      debugPrint("Stats error: $e");
    } finally {
      setState(() => _isStatsLoading = false);
    }
  }

  Future<List<dynamic>> _fetchPendingUsers() async {
    try {
      final response = await http.get(Uri.parse("$baseUrl/get_pending_users.php"));
      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
    return [];
  }

  Future<void> _approveUser(int id) async {
    try {
      final response = await http.post(Uri.parse("$baseUrl/approve_user.php"), body: {"id": id.toString()});
      if (json.decode(response.body)['status'] == "success") {
        _fetchStats(); // Update stats in real-time
        setState(() {}); 
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("User Approved!"), backgroundColor: Colors.green));
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = AppTheme.primaryBlue;

    return Scaffold(
      backgroundColor: AppTheme.backgroundGray,
      appBar: AppBar(
        title: Image.asset(kAppLogoPath, height: 35, errorBuilder: (c, e, s) => const Text("Admin Portal")),
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(() {})),
          IconButton(icon: const Icon(Icons.logout), onPressed: () async { await http.logout(); if (!context.mounted) return; Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Admin'))); }),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("System Statistics", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: primaryBlue)),
            const SizedBox(height: 20),
            Row(
              children: [
                _buildStatCard("Active Faculty", _teacherCount.toString(), Colors.green, Icons.people),
                const SizedBox(width: 15),
                _buildStatCard("Active Students", _studentCount.toString(), Colors.orange, Icons.school),
              ],
            ),
            const SizedBox(height: 40),
            const Text("Pending Approvals", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: primaryBlue)),
            const SizedBox(height: 20),
            FutureBuilder<List<dynamic>>(
              future: _fetchPendingUsers(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.isEmpty) return const Card(child: Padding(padding: EdgeInsets.all(20), child: Center(child: Text("No pending requests."))));

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: snapshot.data!.length,
                  itemBuilder: (context, index) {
                    var user = snapshot.data![index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(user['email'] ?? "No Email", style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("Role: ${user['role'] ?? "N/A"}"),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                          onPressed: () => _approveUser(int.parse(user['id'].toString())),
                          child: const Text("Approve"),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String count, Color color, IconData icon) {
    return Expanded(
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(icon, color: color, size: 30),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              _isStatsLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(count, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
