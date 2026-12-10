import 'package:flutter/material.dart';
import 'qa_http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'qa_fonts.dart';
import 'app_theme.dart';
import 'login_screen.dart';

class StudentDashboard extends StatefulWidget {
  final Map<String, dynamic>? userData;
  const StudentDashboard({super.key, this.userData});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0; 
  List<dynamic> _announcements = [];
  List<dynamic> _studentProgress = [];
  bool _isLoading = false;

  String get baseUrl => http.baseUrl;

  @override
  void initState() {
    super.initState();
    _fetchAnnouncements();
    _fetchStudentProgress();
    _fetchAssignments();
  }

  Future<void> _fetchAnnouncements() async {
    try {
      // Announcements for Student portal (text-only, no slideshow)
      final response = await http.get(Uri.parse("$baseUrl/manage_announcements.php?action=get"));
      if (response.statusCode == 200) {
        if (mounted) setState(() => _announcements = json.decode(response.body));
      }
    } catch (e) {
      debugPrint("Announce error: $e");
    }
  }

  Future<void> _fetchStudentProgress() async {
    final email = widget.userData?['email'];
    if (email == null) return;
    setState(() => _isLoading = true);
    try {
      final response = await http.get(Uri.parse("$baseUrl/get_parent_child_data.php?student_email=$email"));
      if (response.statusCode == 200) {
        if (mounted) setState(() => _studentProgress = json.decode(response.body));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 800;
    final String studentName = widget.userData?['name']?.toString() ?? "Student";

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.backgroundGray,
      appBar: isMobile ? AppBar(
        title: const Text("Student Portal", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: AppTheme.surfaceWhite,
        centerTitle: true,
      ) : null,
      drawer: isMobile ? _buildSidebar(context, studentName) : null,
      body: Row(
        children: [
          if (!isMobile) _buildSidebar(context, studentName),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(context, studentName),
                Expanded(child: _buildMainContent()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, String name) {
    return Container(
      height: 70, padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceWhite,
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textDark)),
          const SizedBox(width: 12),
          const CircleAvatar(backgroundColor: AppTheme.primaryBlue, child: Icon(Icons.person, color: Colors.white, size: 20)),
        ],
      ),
    );
  }

  Widget _buildSidebar(BuildContext context, String name) {
    return Container(
      width: 260, color: AppTheme.primaryBlue,
      child: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          child: Row(children: [
            Image.asset(kAppLogoPath, height: 40, width: 40, fit: BoxFit.cover, errorBuilder: (c,e,s) => const Icon(Icons.school, color: AppTheme.accentYellow)),
            const SizedBox(width: 12),
            const Text("HRSK SYS", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
          ]),
        ),
        _buildSidebarItem(Icons.campaign_outlined, "Announcements", 0),
        _buildSidebarItem(Icons.assignment_outlined, "Assignments", 1),
        _buildSidebarItem(Icons.analytics_outlined, "Progress Monitoring", 2),
        const Spacer(),
        Material(
          color: Colors.transparent,
          child: ListTile(
            leading: const Icon(Icons.logout, color: Colors.white70),
            title: const Text("Logout", style: TextStyle(color: Colors.white70)),
            onTap: () async { await http.logout(); if (!context.mounted) return; Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Student'))); },
          ),
        ),
        const SizedBox(height: 20),
      ]),
    );
  }

  Widget _buildSidebarItem(IconData icon, String title, int index) {
    bool isSelected = _selectedIndex == index;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isSelected ? AppTheme.accentYellow.withOpacity(0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          onTap: () {
            setState(() => _selectedIndex = index);
            if (index == 1) _fetchAssignments();
            if (index == 2) _fetchStudentProgress();
            if (MediaQuery.of(context).size.width < 800) Navigator.pop(context);
          },
          leading: Icon(icon, color: isSelected ? AppTheme.accentYellow : Colors.white70),
          title: Text(title,
              style: TextStyle(
                  color: isSelected ? AppTheme.accentYellow : Colors.white70,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
        ),
      ),
    );
  }

  List<dynamic> _assignments = [];
  bool _isLoadingAssignments = false;

  Future<void> _fetchAssignments() async {
    final email = widget.userData?['email'];
    if (email == null) return;
    
    setState(() => _isLoadingAssignments = true);
    try {
      final response = await http
          .get(Uri.parse("$baseUrl/get_assignments.php?email=$email"))
          .timeout(const Duration(seconds: 10));
          
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) setState(() => _assignments = data);
      }
    } catch (e) {
      debugPrint("Assignment Sync Error: $e");
    } finally {
      if (mounted) setState(() => _isLoadingAssignments = false);
    }
  }

  Widget _buildMainContent() {
    switch (_selectedIndex) {
      case 1: return _buildAssignmentsView();
      case 2: return _buildProgressMonitoring();
      default: return _buildHomeView();
    }
  }

  Widget _buildAssignmentsView() {
    if (_isLoadingAssignments) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("My Assignments", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              IconButton(onPressed: _fetchAssignments, icon: const Icon(Icons.sync, color: AppTheme.primaryBlue)),
            ],
          ),
          const SizedBox(height: 24),
          if (_assignments.isEmpty)
            const Card(child: ListTile(title: Text("No assignments posted yet.")))
          else
            ..._assignments.map((a) => Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                title: Text(a['title']?.toString() ?? "Assignment", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Text(a['description']?.toString() ?? ""),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.book_outlined, size: 14, color: AppTheme.textLight),
                        const SizedBox(width: 4),
                        Text(a['subject_name']?.toString() ?? "General", style: const TextStyle(fontSize: 12)),
                        const SizedBox(width: 16),
                        const Icon(Icons.person_outline, size: 14, color: AppTheme.textLight),
                        const SizedBox(width: 4),
                        Text(a['teacher_name']?.toString() ?? "Faculty", style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
            )).toList(),
        ],
      ),
    );
  }

  Widget _buildHomeView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Dashboard", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 32),
          const Text("School Announcements", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
          const SizedBox(height: 16),
          if (_announcements.isEmpty) 
            const Text("No recent announcements.")
          else 
            ..._announcements.map((a) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const Icon(Icons.campaign, color: Colors.orange),
                title: Text(a['title']?.toString() ?? "Notice", style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(a['content']?.toString() ?? ""),
              ),
            )).toList(),
        ],
      ),
    );
  }

  Widget _buildProgressMonitoring() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Academic Progress", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              IconButton(onPressed: _fetchStudentProgress, icon: const Icon(Icons.sync, color: AppTheme.primaryBlue)),
            ],
          ),
          const SizedBox(height: 24),
          if (_studentProgress.isEmpty)
            const Card(child: ListTile(title: Text("No academic records found.")))
          else
            ..._studentProgress.map((s) => _buildGradeCard(s)).toList(),
        ],
      ),
    );
  }

  Widget _buildGradeCard(Map<String, dynamic> data) {
    // Parse grades and calculate true average
    List<double> quarterGrades = [
      double.tryParse(data['q1']?.toString() ?? '0') ?? 0.0,
      double.tryParse(data['q2']?.toString() ?? '0') ?? 0.0,
      double.tryParse(data['q3']?.toString() ?? '0') ?? 0.0,
      double.tryParse(data['q4']?.toString() ?? '0') ?? 0.0,
    ];

    double activeTotal = 0;
    int activeCount = 0;
    for (var g in quarterGrades) {
      if (g > 0) {
        activeTotal += g;
        activeCount++;
      }
    }
    double currentAvg = activeCount > 0 ? activeTotal / activeCount : 0.0;
    bool isLow = currentAvg < 75 && activeCount > 0;

    String getRemark(double avg) {
      if (avg <= 0) return "--";
      if (avg >= 95) return "Excellent";
      if (avg >= 90) return "Very Good";
      if (avg >= 85) return "Good";
      if (avg >= 75) return "Satisfactory";
      return "Needs Improvement";
    }

    String remark = getRemark(currentAvg);

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBlue.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            // Top Section: Subject & Main Metric
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['subject_name'] ?? "Subject",
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.person_outline, size: 14, color: AppTheme.textLight),
                            const SizedBox(width: 4),
                            Text(
                              "Instructor: ${data['teacher_name'] ?? 'Faculty'}",
                              style: GoogleFonts.inter(color: AppTheme.textLight, fontSize: 13),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: isLow ? Colors.red[50] : const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isLow ? Colors.red[100]! : const Color(0xFFDCFCE7),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          "CURRENT AVG",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isLow ? Colors.red : const Color(0xFF166534),
                          ),
                        ),
                        Text(
                          "${currentAvg.toStringAsFixed(2)}%",
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: isLow ? Colors.red : const Color(0xFF15803D),
                          ),
                        ),
                        if (activeCount > 0)
                          Text(
                            remark.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: isLow ? Colors.red[700] : const Color(0xFF166534),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            // Middle Section: Quarterly Grid
            Container(
              color: const Color(0xFFF8FAFC),
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildQuarterBox("Q1", quarterGrades[0]),
                  _buildQuarterBox("Q2", quarterGrades[1]),
                  _buildQuarterBox("Q3", quarterGrades[2]),
                  _buildQuarterBox("Q4", quarterGrades[3]),
                ],
              ),
            ),

            // Footer: Calculation Transparency
            InkWell(
              onTap: () => _showCalculationDetails(context, data),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.info_outline, size: 14, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Text(
                      "How is this grade calculated?",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue[700],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuarterBox(String label, double grade) {
    bool isPending = grade <= 0;
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: AppTheme.textLight,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isPending ? "--" : grade.toStringAsFixed(1),
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: isPending ? Colors.grey[400] : AppTheme.textDark,
          ),
        ),
      ],
    );
  }

  void _showCalculationDetails(BuildContext context, Map<String, dynamic> data) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(32),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Grading Formula",
              style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
            ),
            const SizedBox(height: 8),
            const Text("Grades are derived from the following weighted components:"),
            const SizedBox(height: 24),
            _buildFormulaRow("Performance Tasks", "50%", Colors.blue),
            const SizedBox(height: 12),
            _buildFormulaRow("Written Works", "30%", Colors.orange),
            const SizedBox(height: 12),
            _buildFormulaRow("Quarterly Assessment", "20%", Colors.purple),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lightbulb_outline, color: Colors.amber),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Dynamic Weighting: Future quarters are excluded from the average calculation to maintain an accurate current standing.",
                      style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildFormulaRow(String title, String weight, Color color) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(weight, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: double.parse(weight.replaceAll('%', '')) / 100,
          backgroundColor: color.withOpacity(0.1),
          color: color,
          borderRadius: BorderRadius.circular(10),
          minHeight: 8,
        ),
      ],
    );
  }
}
