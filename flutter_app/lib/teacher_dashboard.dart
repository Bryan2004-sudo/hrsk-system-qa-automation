import 'package:flutter/material.dart';
import 'qa_http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'qa_fonts.dart';
import 'app_theme.dart';
import 'login_screen.dart';

const String kAppLogoPath = 'assets/images/holy_logo.jpg';

class TeacherDashboard extends StatefulWidget {
  final Map<String, dynamic>? userData;
  const TeacherDashboard({super.key, this.userData});

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedIndex = 0;
  String? _selectedSubject;
  int _selectedSYId = 101;
  String _selectedSY = 'QA-2026';
  String _searchQuery = "";

  List<dynamic> _students = [];
  List<dynamic> _filteredStudents = [];
  List<dynamic> _assignments = [];
  bool _isLoading = false;
  bool _isLoadingAssignments = false;

  final TextEditingController q1Controller = TextEditingController();
  final TextEditingController q2Controller = TextEditingController();
  final TextEditingController q3Controller = TextEditingController();
  final TextEditingController q4Controller = TextEditingController();
  final TextEditingController assignTitleController = TextEditingController();
  final TextEditingController assignDescController = TextEditingController();
  final TextEditingController announcementController = TextEditingController();

  String get baseUrl => http.baseUrl;

  @override
  void initState() {
    super.initState();
    _fetchStudents();
    _refreshAssignments();
  }

  @override
  void dispose() {
    q1Controller.dispose();
    q2Controller.dispose();
    q3Controller.dispose();
    q4Controller.dispose();
    assignTitleController.dispose();
    assignDescController.dispose();
    announcementController.dispose();
    super.dispose();
  }

  Future<void> _fetchStudents() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      String range = widget.userData?['assigned_grades']?.toString() ?? "";
      if (range == "N/A" || range.isEmpty) {
        range = "1-10";
      }

      final response = await http
          .get(Uri.parse("$baseUrl/get_teacher_students.php?range=$range"))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _students = data;
            _applyFilters();
          });
        }
      }
    } catch (e) {
      debugPrint("Fetch error: $e");
      _showSnackBar("Database Sync Failure", isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshAssignments() async {
    setState(() => _isLoadingAssignments = true);
    try {
      final email = widget.userData?['email'];
      final response = await http
          .get(Uri.parse("$baseUrl/get_teacher_assignments.php?email=$email"))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (mounted) {
          setState(() {
            _assignments = decoded is List ? decoded : [];
          });
        }
      }
    } catch (e) {
      debugPrint("Fetch assignments error: $e");
    } finally {
      if (mounted) setState(() => _isLoadingAssignments = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredStudents = _students.where((s) {
        bool matchesSearch = s['name'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
            s['student_no'].toString().contains(_searchQuery);

        if (_selectedSubject == null) return matchesSearch;

        String gradeNum = _selectedSubject!.replaceAll(RegExp(r'[^0-9]'), '');
        String studentGrade = s['grade_level'].toString().replaceAll(RegExp(r'[^0-9]'), '');
        return matchesSearch && (studentGrade == gradeNum);
      }).toList();
    });
  }

  Future<void> _fetchGrades(String studentEmail) async {
    if (_selectedSubject == null) return;
    try {
      final response = await http.get(Uri.parse(
          "$baseUrl/get_student_grades.php?student_email=$studentEmail&subject_name=$_selectedSubject"))
          .timeout(const Duration(seconds: 10));

      final res = json.decode(response.body);
      if (res['status'] == "success") {
        final data = res['data'];
        q1Controller.text = data['q1']?.toString() ?? "0";
        q2Controller.text = data['q2']?.toString() ?? "0";
        q3Controller.text = data['q3']?.toString() ?? "0";
        q4Controller.text = data['q4']?.toString() ?? "0";
      }
    } catch (e) {
      debugPrint("Grade fetch error: $e");
    }
  }

  Future<void> _saveGrades(String studentEmail) async {
    if (_selectedSubject == null) return;
    try {
      final response = await http.post(Uri.parse("$baseUrl/save_quarterly_grades.php"), body: {
        "student_email": studentEmail,
        "subject_name": _selectedSubject,
        "q1": q1Controller.text,
        "q2": q2Controller.text,
        "q3": q3Controller.text,
        "q4": q4Controller.text,
      }).timeout(const Duration(seconds: 10));

      if (json.decode(response.body)['status'] == "success") {
        _showSnackBar("Student Record Synchronized Successfully");
      }
    } catch (e) {
      _showSnackBar("Critical Error: Grade sync failed.", isError: true);
    }
  }

  Future<void> _submitAssignment() async {
    if (_selectedSubject == null) {
      _showSnackBar("Please select a subject first.", isError: true);
      return;
    }

    try {
      final response = await http.post(Uri.parse("$baseUrl/add_assignment.php"), body: {
        "teacher_email": widget.userData?['email'] ?? "",
        "subject_name": _selectedSubject!,
        "title": assignTitleController.text.trim(),
        "description": assignDescController.text.trim(),
        "sy_id": _selectedSYId.toString(),
      }).timeout(const Duration(seconds: 10));

      final data = json.decode(response.body);
      if (data['status'] == "success") {
        _showSnackBar("Assignment broadcasted to all $_selectedSubject students");
        assignTitleController.clear();
        assignDescController.clear();
        _refreshAssignments();
      } else {
        _showSnackBar(data['message'] ?? "Broadcast failed.", isError: true);
      }
    } catch (e) {
      _showSnackBar("Connection error: $e", isError: true);
    }
  }

  Future<void> _deleteAssignment(int assignmentId) async {
    try {
      final response = await http.post(Uri.parse("$baseUrl/delete_assignment.php"), body: {
        "assignment_id": assignmentId.toString(),
      }).timeout(const Duration(seconds: 10));

      final data = json.decode(response.body);
      if (data['status'] == "success") {
        _showSnackBar("Assignment deleted successfully");
        _refreshAssignments();
      } else {
        _showSnackBar("Failed to delete assignment", isError: true);
      }
    } catch (e) {
      _showSnackBar("Error deleting assignment", isError: true);
    }
  }

  Future<void> _updateAssignment(int assignmentId, String newTitle, String newDescription) async {
    try {
      final response = await http.post(Uri.parse("$baseUrl/update_assignment.php"), body: {
        "assignment_id": assignmentId.toString(),
        "title": newTitle.trim(),
        "description": newDescription.trim(),
      }).timeout(const Duration(seconds: 10));

      final data = json.decode(response.body);
      if (data['status'] == "success") {
        _showSnackBar("Assignment updated successfully");
        _refreshAssignments();
      } else {
        _showSnackBar(data['message'] ?? "Failed to update assignment", isError: true);
      }
    } catch (e) {
      _showSnackBar("Error updating assignment", isError: true);
    }
  }

  void _showEditAssignmentDialog(dynamic assignment) {
    final titleController = TextEditingController(text: assignment['title'] ?? "");
    final descController = TextEditingController(text: assignment['description'] ?? "");
    int assignmentId = assignment['id'] ?? 0;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Edit Assignment", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
              Text(assignment['subject_name'] ?? "Subject", style: TextStyle(color: Colors.blueGrey[400])),
              const SizedBox(height: 24),
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: "Assignment Title",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: "Instructions",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("CANCEL"),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () {
                      if (titleController.text.trim().isEmpty) {
                        _showSnackBar("Please enter a title", isError: true);
                        return;
                      }
                      _updateAssignment(assignmentId, titleController.text, descController.text);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(minimumSize: const Size(150, 45)),
                    child: const Text("SAVE CHANGES"),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF166534),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(24),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 1100;
    final teacherName = widget.userData?['name']?.toString() ?? "Teacher";

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF8FAFC),
      drawer: isMobile ? _buildSidebar(context, teacherName) : null,
      body: Row(
        children: [
          if (!isMobile) _buildSidebar(context, teacherName),
          Expanded(
            child: Column(
              children: [
                _buildHeader(context, teacherName, isMobile),
                Expanded(
                  child: Container(
                    padding: EdgeInsets.fromLTRB(32, _selectedSubject != null ? 12 : 32, 32, 32),
                    child: SingleChildScrollView(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _buildCurrentView(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String name, bool isMobile) {
    bool isSubjectView = _selectedIndex == 1 && _selectedSubject != null;

    return Container(
      height: 85,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          if (isMobile && !isSubjectView)
            IconButton(
              icon: const Icon(Icons.menu, color: AppTheme.primaryBlue),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
          if (isSubjectView) ...[
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.primaryBlue),
              onPressed: () => setState(() {
                _selectedSubject = null;
                _applyFilters();
              }),
            ),
            const SizedBox(width: 8),
            Text(_selectedSubject!,
                style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold, fontSize: 22, color: AppTheme.primaryBlue)),
            const Spacer(),
            if (!isMobile) ...[
              SizedBox(
                width: 300,
                height: 45,
                child: TextField(
                  onChanged: (v) {
                    _searchQuery = v;
                    _applyFilters();
                  },
                  decoration: InputDecoration(
                    hintText: "Search students...",
                    hintStyle: const TextStyle(fontSize: 14),
                    prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.primaryBlue),
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: () => _showAddAssignmentDialog(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text("ASSIGN TO ALL", style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentYellow,
                  foregroundColor: AppTheme.primaryBlue,
                  minimumSize: const Size(0, 45),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ] else ...[
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Welcome back,", style: TextStyle(color: Colors.blueGrey[400], fontSize: 14)),
                Text(name,
                    style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold, fontSize: 20, color: AppTheme.primaryBlue)),
              ],
            ),
            const Spacer(),
            if (!isMobile) ...[
              _buildSYDropdown(),
              const SizedBox(width: 20),
              IconButton(
                onPressed: _fetchStudents,
                icon: const Icon(Icons.sync_rounded, color: AppTheme.primaryBlue),
                tooltip: "Refresh Student List",
              ),
            ],
          ],
          const SizedBox(width: 12),
          const CircleAvatar(
            radius: 22,
            backgroundColor: AppTheme.backgroundGray,
            child: Icon(Icons.person_outline, color: AppTheme.primaryBlue),
          ),
        ],
      ),
    );
  }

  Widget _buildSYDropdown() {
    return Container(
      width: 180,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedSY,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.primaryBlue),
          style: const TextStyle(color: AppTheme.primaryBlue, fontWeight: FontWeight.bold),
          items: const [
            DropdownMenuItem(value: 'QA-2026', child: Text('QA-2026')),
          ],
          onChanged: (v) {
            if (v != null) {
              setState(() {
                _selectedSY = v;
                _selectedSYId = 101;
              });
            }
          },
        ),
      ),
    );
  }

  Widget _buildSidebar(BuildContext context, String name) {
    return Container(
      width: 280,
      color: AppTheme.primaryBlue,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(32.0),
            child: Row(
              children: [
                const Icon(Icons.school, color: AppTheme.accentYellow, size: 40),
                const SizedBox(width: 12),
                Text("HRSK LMS", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildSidebarItem(Icons.grid_view_rounded, "Dashboard", 0),
          _buildSidebarItem(Icons.book_rounded, "Portal Management", 1),
          _buildSidebarItem(Icons.assignment_rounded, "Assignments", 2),
          _buildSidebarItem(Icons.campaign_rounded, "Announcements", 3),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Material(
                color: Colors.transparent,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  onTap: () async { await http.logout(); if (!context.mounted) return; Navigator.pushReplacement(
                      context, MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Admin'))); },
                  leading: const Icon(Icons.logout_rounded, color: AppTheme.accentYellow),
                  title: const Text("Sign Out", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarItem(IconData icon, String title, int index) {
    bool isSelected = _selectedIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accentYellow : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Material(
          color: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            onTap: () {
              setState(() {
                _selectedIndex = index;
                if (index != 1) _selectedSubject = null;
                _applyFilters();
              });
              if (index == 2) _refreshAssignments();
              if (MediaQuery.of(context).size.width < 1100) Navigator.pop(context);
            },
            leading: Icon(icon, color: isSelected ? AppTheme.primaryBlue : Colors.white70),
            title: Text(title,
                style: TextStyle(
                    color: isSelected ? AppTheme.primaryBlue : Colors.white70,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500)),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentView() {
    switch (_selectedIndex) {
      case 0: return _buildHomeView();
      case 1: return _selectedSubject == null ? _buildSubjectGrid() : _buildStudentManagement();
      case 2: return _buildAssignmentCenter();
      case 3: return _buildAnnouncements();
      default: return _buildHomeView();
    }
  }

  // ✅ IMPROVED: Dashboard Overview - Compact layout, no unused space
  Widget _buildHomeView() {
    return SingleChildScrollView(
      child: Column(
        key: const ValueKey('home_view'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text("Dashboard Overview", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () => setState(() => _selectedIndex = 1),
                icon: const Icon(Icons.add_task),
                label: const Text("NEW ASSIGNMENT"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentYellow,
                  foregroundColor: AppTheme.primaryBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20), // ✅ Reduced from 24
          LayoutBuilder(
            builder: (context, constraints) {
              double cardWidth = (constraints.maxWidth - 48) / (constraints.maxWidth > 900 ? 4 : 2);
              return Wrap(
                spacing: 12, // ✅ Reduced from 16
                runSpacing: 12, // ✅ Reduced from 16
                children: [
                  _buildStatCard("Total Students", _students.length.toString(), Icons.people_rounded, Colors.blue, cardWidth),
                  _buildStatCard("Active Courses", "8", Icons.book_rounded, Colors.orange, cardWidth),
                  _buildStatCard("Assignments", _assignments.length.toString(), Icons.assignment_rounded, Colors.green, cardWidth),
                  _buildStatCard("Avg. Grade", "88%", Icons.analytics_rounded, Colors.purple, cardWidth),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16), // ✅ Reduced from 20
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16), // ✅ Reduced from 20
        boxShadow: [
          BoxShadow(color: color.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 2)), // ✅ Reduced blur
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 12), // ✅ Reduced from 16
          Text(value, style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)), // ✅ Reduced from 24
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.w500, fontSize: 12)), // ✅ Reduced from 13
        ],
      ),
    );
  }

  Widget _buildSubjectGrid({bool isQuick = false}) {
    String range = widget.userData?['assigned_grades']?.toString() ?? "";
    if (range == "N/A" || range.isEmpty) {
      range = widget.userData?['role']?.toString().contains("1-6") == true ? "1-6" : "7-10";
    }

    List<String> subjects = [];
    if (range == "1-6") {
      for (int i = 1; i <= 6; i++) {
        subjects.addAll(["Math $i", "Science $i", "English $i"]);
      }
    } else {
      for (int i = 7; i <= 10; i++) {
        subjects.addAll(["Math $i", "Science $i", "English $i"]);
      }
    }

    if (isQuick) subjects = subjects.take(6).toList();

    return GridView.builder(
      key: ValueKey('subject_grid_${subjects.length}'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 350,
        childAspectRatio: 1.3,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: subjects.length,
      itemBuilder: (context, i) {
        return _buildSubjectCard(subjects[i]);
      },
    );
  }

  Widget _buildSubjectCard(String title) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedSubject = title;
          _selectedIndex = 1;
          _applyFilters();
        });
      },
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.primaryBlue, Color(0xFF1E40AF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: AppTheme.primaryBlue.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -20,
              bottom: -20,
              child: Icon(Icons.book_rounded, size: 100, color: Colors.white.withOpacity(0.1)),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text("Grade ${title.split(' ').last}", style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppTheme.accentYellow, borderRadius: BorderRadius.circular(8)),
                    child: const Text("Manage Class", style: TextStyle(color: AppTheme.primaryBlue, fontWeight: FontWeight.bold, fontSize: 10)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentManagement() {
    return Column(
      key: const ValueKey('student_mgmt_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (MediaQuery.of(context).size.width < 1100) ...[
          TextField(
            onChanged: (v) {
              _searchQuery = v;
              _applyFilters();
            },
            decoration: InputDecoration(
              hintText: "Search student name...",
              prefixIcon: const Icon(Icons.search, color: AppTheme.primaryBlue),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _showAddAssignmentDialog(),
            icon: const Icon(Icons.add),
            label: const Text("ASSIGN TO ALL"),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentYellow,
                foregroundColor: AppTheme.primaryBlue,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ),
          const SizedBox(height: 24),
        ],
        _isLoading
            ? const Center(child: CircularProgressIndicator())
            : GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 400,
            childAspectRatio: 1.7,
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
          ),
          itemCount: _filteredStudents.length,
          itemBuilder: (context, i) {
            final student = _filteredStudents[i];
            return _buildStudentCard(student);
          },
        ),
      ],
    );
  }

  Widget _buildStudentCard(dynamic student) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 24,
                backgroundColor: AppTheme.backgroundGray,
                child: Icon(Icons.person_rounded, size: 24, color: AppTheme.primaryBlue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(student['name'] ?? "Unknown",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    Text("SN: ${student['student_no']}", style: TextStyle(color: Colors.blueGrey[400], fontSize: 12)),
                    Text("Grade ${student['grade_level']}", style: TextStyle(color: AppTheme.primaryBlue, fontWeight: FontWeight.w600, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    if (_selectedSubject == null) {
                      _showSnackBar("Please select a subject first.", isError: true);
                    } else {
                      _showGradesDialog(student);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEFF6FF),
                    foregroundColor: AppTheme.primaryBlue,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 36),
                  ),
                  child: const Text("VIEW GRADES", style: TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    _showSnackBar("Opening student records...");
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentYellow.withOpacity(0.2),
                    foregroundColor: AppTheme.primaryBlue,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 36),
                  ),
                  child: const Text("TASKS", style: TextStyle(fontSize: 11)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ✅ IMPROVED: Assignment Center - Better UI with edit/delete buttons
  Widget _buildAssignmentCenter() {
    return Column(
      key: const ValueKey('assignment_center_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text("Assignment Center", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
            IconButton(onPressed: _refreshAssignments, icon: const Icon(Icons.refresh, color: AppTheme.primaryBlue)),
          ],
        ),
        const SizedBox(height: 24),
        _isLoadingAssignments
            ? const Center(child: CircularProgressIndicator())
            : _assignments.isEmpty
            ? const Center(
          child: Padding(
            padding: EdgeInsets.all(40.0),
            child: Text("No assignments created yet."),
          ),
        )
            : ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _assignments.length,
          itemBuilder: (context, index) {
            final a = _assignments[index];
            return _buildAssignmentCardNew(a);
          },
        ),
      ],
    );
  }

  // ✅ NEW: Improved Assignment Card with title and edit/delete buttons
  Widget _buildAssignmentCardNew(dynamic assignment) {
    int assignmentId = assignment['id'] ?? 0;
    String title = assignment['title'] ?? "Assignment";
    String subject = assignment['subject_name'] ?? "Subject";
    String description = assignment['description'] ?? "";

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with title and action buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryBlue,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subject,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.blueGrey[400],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              PopupMenuButton(
                itemBuilder: (context) => [
                  PopupMenuItem(
                    child: Row(
                      children: const [
                        Icon(Icons.edit, size: 18, color: AppTheme.primaryBlue),
                        SizedBox(width: 8),
                        Text("Edit"),
                      ],
                    ),
                    onTap: () {
                      _showEditAssignmentDialog(assignment);
                    },
                  ),
                  PopupMenuItem(
                    child: Row(
                      children: const [
                        Icon(Icons.delete, size: 18, color: Colors.red),
                        SizedBox(width: 8),
                        Text("Delete"),
                      ],
                    ),
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text("Delete Assignment?"),
                          content: const Text("This action cannot be undone."),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text("CANCEL"),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pop(context);
                                _deleteAssignment(assignmentId);
                              },
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                              child: const Text("DELETE"),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                icon: const Icon(Icons.more_vert_rounded, color: AppTheme.primaryBlue),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Description preview
          if (description.isNotEmpty) ...[
            Text(
              description.length > 100 ? "${description.substring(0, 100)}..." : description,
              style: TextStyle(
                fontSize: 13,
                color: Colors.blueGrey[600],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Status badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFDCFCE7)),
            ),
            child: const Text(
              "✓ Broadcasted to class",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF166534),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ✅ IMPROVED: Announcement Feed - Removed file/photo upload buttons
  Widget _buildAnnouncements() {
    return Column(
      key: const ValueKey('announcements_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Announcements Feed", style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              TextField(
                controller: announcementController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: "What's happening in class?",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  hintStyle: TextStyle(color: Colors.blueGrey[400]),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      if (announcementController.text.trim().isEmpty) {
                        _showSnackBar("Please enter an announcement", isError: true);
                      } else {
                        _showSnackBar("Announcement posted successfully!");
                        announcementController.clear();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentYellow,
                      foregroundColor: AppTheme.primaryBlue,
                      minimumSize: const Size(140, 50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text("POST", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showAddAssignmentDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("New Assignment", style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
              Text("Broadcasting to $_selectedSubject", style: TextStyle(color: Colors.blueGrey[400])),
              const SizedBox(height: 24),
              TextField(
                controller: assignTitleController,
                decoration: InputDecoration(labelText: "Assignment Title", border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: assignDescController,
                maxLines: 4,
                decoration: InputDecoration(labelText: "Instructions", border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text("DISCARD")),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () {
                      if (assignTitleController.text.trim().isEmpty) {
                        _showSnackBar("Please enter a title", isError: true);
                        return;
                      }
                      _submitAssignment();
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(minimumSize: const Size(150, 45)),
                    child: const Text("PUBLISH NOW"),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGradesDialog(dynamic student) async {
    await _fetchGrades(student['email']);
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          double q1 = double.tryParse(q1Controller.text) ?? 0;
          double q2 = double.tryParse(q2Controller.text) ?? 0;
          double q3 = double.tryParse(q3Controller.text) ?? 0;
          double q4 = double.tryParse(q4Controller.text) ?? 0;
          double avg = (q1 + q2 + q3 + q4) / 4;
          bool passed = avg >= 75;

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            padding: const EdgeInsets.all(32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Grading Management", style: TextStyle(color: Colors.blueGrey[400])),
                        Text(student['name'], style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
                      ],
                    ),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                  ],
                ),
                const SizedBox(height: 40),
                Row(
                  children: [
                    Expanded(child: _buildGradeInputField("Quarter 1", q1Controller, (v) => setModalState(() {}))),
                    const SizedBox(width: 16),
                    Expanded(child: _buildGradeInputField("Quarter 2", q2Controller, (v) => setModalState(() {}))),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildGradeInputField("Quarter 3", q3Controller, (v) => setModalState(() {}))),
                    const SizedBox(width: 16),
                    Expanded(child: _buildGradeInputField("Quarter 4", q4Controller, (v) => setModalState(() {}))),
                  ],
                ),
                const SizedBox(height: 40),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: passed ? Colors.green[50] : Colors.red[50],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Final Average", style: TextStyle(fontWeight: FontWeight.w600)),
                          Text(avg.toStringAsFixed(2), style: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.bold, color: passed ? Colors.green : Colors.red)),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: passed ? Colors.green : Colors.red, borderRadius: BorderRadius.circular(12)),
                        child: Text(passed ? "PASSED" : "FAILED", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: () {
                      _saveGrades(student['email']);
                      Navigator.pop(context);
                    },
                    child: const Text("SYNC & SAVE RECORDS"),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildGradeInputField(String label, TextEditingController ctrl, Function(String) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey)),
        const SizedBox(height: 8),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: "0.00",
            filled: true,
            fillColor: const Color(0xFFF1F5F9),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
      ],
    );
  }
}