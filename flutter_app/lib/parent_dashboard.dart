import 'package:flutter/material.dart';
import 'qa_http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'qa_fonts.dart';
import 'app_theme.dart';
import 'login_screen.dart';

class ParentDashboard extends StatefulWidget {
  final Map<String, dynamic>? userData;
  const ParentDashboard({super.key, this.userData});

  @override
  State<ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<ParentDashboard> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0; 

  List<dynamic> _slideshowImages = [];
  bool _isSlideshowLoading = false;
  List<dynamic> _studentProgress = [];
  bool _isLoadingProgress = false;
  List<dynamic> _announcements = [];

  // Slideshow Controller
  late PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;
  bool _isHovered = false;

  String get baseUrl => http.baseUrl;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _fetchSlideshow();
    _fetchAnnouncements();
    _fetchStudentProgress();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startSlideshowTimer() {
    _timer?.cancel();
    if (_slideshowImages.length > 1) {
      // SLIDE EVERY 4 SECONDS
      _timer = Timer.periodic(const Duration(seconds: 4), (Timer timer) {
        if (_pageController.hasClients && !_isHovered) {
          _currentPage = (_currentPage + 1) % _slideshowImages.length;
          _pageController.animateToPage(
            _currentPage,
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeInOut,
          );
        }
      });
    }
  }

  Future<void> _fetchAnnouncements() async {
    try {
      final response = await http.get(Uri.parse("$baseUrl/manage_announcements.php?action=get"));
      if (response.statusCode == 200) {
        setState(() => _announcements = json.decode(response.body));
      }
    } catch (e) {
      debugPrint("Announce error: $e");
    }
  }

  Future<void> _fetchSlideshow() async {
    if (!mounted) return;
    setState(() => _isSlideshowLoading = true);
    try {
      final response = await http.get(Uri.parse("$baseUrl/manage_slideshow.php?action=get"));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _slideshowImages = (data is List) ? data : [];
            _currentPage = 0;
          });
          if (_slideshowImages.isNotEmpty) _startSlideshowTimer();
        }
      }
    } catch (e) {
      debugPrint("Slideshow error: $e");
    } finally {
      if (mounted) setState(() => _isSlideshowLoading = false);
    }
  }

  Future<void> _fetchStudentProgress() async {
    final parentEmail = widget.userData?['email'];
    setState(() => _isLoadingProgress = true);
    try {
      final response = await http.get(Uri.parse("$baseUrl/get_parent_child_data.php?parent_email=$parentEmail"));
      if (response.statusCode == 200) {
        setState(() => _studentProgress = json.decode(response.body));
      }
    } finally { if (mounted) setState(() => _isLoadingProgress = false); }
  }

  @override
  Widget build(BuildContext context) {
    bool isMobile = MediaQuery.of(context).size.width < 800;
    final parentName = widget.userData?['name']?.toString() ?? "Parent";

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.backgroundGray,
      appBar: isMobile ? AppBar(title: const Text("Parent Portal"), backgroundColor: AppTheme.surfaceWhite) : null,
      drawer: isMobile ? _buildSidebar(context, parentName) : null,
      body: Row(
        children: [
          if (!isMobile) _buildSidebar(context, parentName),
          Expanded(child: Column(children: [_buildTopBar(parentName), Expanded(child: _buildMainContent())])),
        ],
      ),
    );
  }

  Widget _buildTopBar(String name) {
    return Container(
      height: 70, padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(color: AppTheme.surfaceWhite, border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB)))),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(width: 12),
        const CircleAvatar(backgroundColor: AppTheme.primaryBlue, child: Icon(Icons.person, color: Colors.white, size: 20)),
      ]),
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
            title: const Text("Logout"),
            onTap: () async { await http.logout(); if (!context.mounted) return; Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Parent'))); },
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
          title: Text(title, style: TextStyle(color: isSelected ? AppTheme.accentYellow : Colors.white70)),
        ),
      ),
    );
  }

  List<dynamic> _assignments = [];
  bool _isLoadingAssignments = false;

  // Replace the _fetchAssignments() method in your ParentDashboard with this:

  // Replace the _fetchAssignments() method in your ParentDashboard with this:

  Future<void> _fetchAssignments() async {
    if (_studentProgress.isEmpty) await _fetchStudentProgress();
    if (_studentProgress.isEmpty) return;

    // Debug: Print what we actually have
    debugPrint("Student Progress Data: ${_studentProgress[0]}");

    // Try multiple field names
    final studentEmail = _studentProgress[0]['student_email'] ??
        _studentProgress[0]['email'] ??
        _studentProgress[0]['student_email_address'] ?? "";

    debugPrint("Using student email: $studentEmail");

    if (studentEmail == "") {
      debugPrint("No student email found!");
      return;
    }

    setState(() => _isLoadingAssignments = true);
    try {
      final response = await http.get(Uri.parse("$baseUrl/get_assignments.php?email=$studentEmail"));
      debugPrint("Assignments Response: ${response.body}");

      if (response.statusCode == 200) {
        try {
          final decodedData = json.decode(response.body);

          // Handle both array and object responses
          if (decodedData is List) {
            if (mounted) setState(() => _assignments = decodedData);
          } else if (decodedData is Map) {
            // If it's an error object, treat as empty
            debugPrint("Error response from API: $decodedData");
            if (mounted) setState(() => _assignments = []);
          } else {
            if (mounted) setState(() => _assignments = []);
          }
        } catch (decodeError) {
          debugPrint("JSON decode error: $decodeError");
          if (mounted) setState(() => _assignments = []);
        }
      }
    } catch (e) {
      debugPrint("Assignment fetch error: $e");
      if (mounted) setState(() => _assignments = []);
    } finally {
      if (mounted) setState(() => _isLoadingAssignments = false);
    }
  }

  Widget _buildMainContent() {
    if (_selectedIndex == 1) return _buildAssignmentsView();
    if (_selectedIndex == 2) return _buildProgressView();
    return _buildAnnouncementsView();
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
              const Text("Student Assignments", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              IconButton(onPressed: _fetchAssignments, icon: const Icon(Icons.sync, color: AppTheme.primaryBlue)),
            ],
          ),
          const SizedBox(height: 24),
          if (_assignments.isEmpty)
            const Card(child: ListTile(title: Text("No assignments found for your child.")))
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

  Widget _buildAnnouncementsView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _buildSlideshow(),
        const SizedBox(height: 32),
        const Text("School Announcements", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        if (_announcements.isEmpty) const Text("No recent updates.") else
        ..._announcements.map((a) => _buildCard(a['title']?.toString() ?? "Notice", "Admin", a['content']?.toString() ?? "", AppTheme.primaryBlue)).toList(),
      ]),
    );
  }

  Widget _buildSlideshow() {
    if (_isSlideshowLoading) return const SizedBox(height: 250, child: Center(child: CircularProgressIndicator()));
    if (_slideshowImages.isEmpty) return const SizedBox.shrink();
    
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: SizedBox(
        height: 300,
        child: PageView.builder(
          controller: _pageController,
          itemCount: _slideshowImages.length,
          onPageChanged: (int index) => _currentPage = index,
          itemBuilder: (context, index) {
            final img = _slideshowImages[index];
            String rawPath = (img['image_url'] ?? "").toString();
            
            // --- SURGICAL URL CLEANER ---
            // If path contains doubled/tripled prefixes, extract only the part starting with 'uploads/'
            String cleanPath = rawPath;
            if (rawPath.contains('uploads/')) {
              cleanPath = rawPath.substring(rawPath.lastIndexOf('uploads/'));
            }
            
            String finalUrl = "${baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'}${cleanPath.replaceAll(RegExp(r'^/+'), '')}";
            finalUrl = finalUrl.replaceAll('localhost', kIsWeb ? 'localhost' : '10.0.2.2');
            
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: Stack(fit: StackFit.expand, children: [
                  Image.network(
                    finalUrl, 
                    fit: BoxFit.cover, 
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.grey[300], 
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.broken_image, size: 40, color: Colors.grey),
                            const SizedBox(height: 10),
                            const Text("Failed to load image", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 12)),
                            Text(finalUrl, style: const TextStyle(color: Colors.grey, fontSize: 8), textAlign: TextAlign.center),
                          ],
                        ),
                      )
                    ),
                  ),
                  Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Colors.black.withOpacity(0.5), Colors.transparent]))),
                  Positioned(bottom: 20, left: 20, right: 20, child: Text(img['caption'] ?? "School Update", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18))),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildProgressView() {
    if (_isLoadingProgress) return const Center(child: CircularProgressIndicator());
    String childName = _studentProgress.isNotEmpty
        ? _studentProgress[0]['student_name']?.toString() ?? "Monitored Student"
        : "Monitored Student";
    return SingleChildScrollView(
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
                  const Text("Progress Monitoring", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  Text("Student: $childName", style: const TextStyle(fontSize: 16, color: Colors.blueGrey)),
                ],
              ),
              IconButton(onPressed: _fetchStudentProgress, icon: const Icon(Icons.sync, color: AppTheme.primaryBlue)),
            ],
          ),
          const SizedBox(height: 24),
          if (_studentProgress.isEmpty)
            const Card(child: ListTile(title: Text("No academic records found for this student.")))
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
              onTap: () => _showCalculationDetails(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.info_outline, size: 14, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Text(
                      "Review grading breakdown",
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

  void _showCalculationDetails(BuildContext context) {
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
              "Calculation Transparency",
              style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
            ),
            const SizedBox(height: 8),
            const Text("This student's current average is calculated by ignoring unweighted (empty) quarters to prevent grade skewing."),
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
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.red),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Alert: If a student misses a quarter assessment, the average will drop significantly once the '0' is officially encoded.",
                      style: TextStyle(fontSize: 12, color: Colors.red[900], fontWeight: FontWeight.w500),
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

  Widget _buildCard(String title, String from, String body, Color color) {
    return Card(child: Container(decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 5))), padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), Text("From: $from", style: const TextStyle(color: Colors.grey, fontSize: 12)), const SizedBox(height: 10), Text(body)])));
  }
}
