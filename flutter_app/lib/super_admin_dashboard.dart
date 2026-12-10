import 'package:flutter/material.dart';
import 'qa_http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'login_screen.dart';
import 'app_theme.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class SuperAdminDashboard extends StatefulWidget {
  const SuperAdminDashboard({super.key});

  @override
  State<SuperAdminDashboard> createState() => _SuperAdminDashboardState();
}

class _SuperAdminDashboardState extends State<SuperAdminDashboard> {
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController parentEmailController = TextEditingController();
  final TextEditingController parentNameController = TextEditingController();
  final TextEditingController facultyNameController = TextEditingController();
  final TextEditingController facultyEmailController = TextEditingController();
  final TextEditingController facultyPasswordController = TextEditingController();
  final TextEditingController announceTitleController = TextEditingController();
  final TextEditingController announceContentController = TextEditingController();
  
  String selectedGrade = '1';
  String selectedFacultyRole = 'Teacher (1-6)';
  bool isProcessing = false;
  int _currentView = 0; 
  List<dynamic> _slideshowList = [];

  final ImagePicker _picker = ImagePicker();

  String get baseUrl => http.baseUrl;

  @override
  void initState() {
    super.initState();
    _fetchSlideshowList();
  }

  @override
  void dispose() {
    firstNameController.dispose(); lastNameController.dispose();
    emailController.dispose(); passwordController.dispose();
    parentEmailController.dispose(); parentNameController.dispose();
    facultyNameController.dispose(); facultyEmailController.dispose(); facultyPasswordController.dispose();
    announceTitleController.dispose(); announceContentController.dispose();
    super.dispose();
  }

  Future<void> _fetchSlideshowList() async {
    try {
      final response = await http.get(Uri.parse("$baseUrl/manage_slideshow.php?action=get"));
      if (response.statusCode == 200) setState(() => _slideshowList = json.decode(response.body));
    } catch (e) { debugPrint("Error: $e"); }
  }

  Future<void> _postAnnouncement() async {
    if (announceTitleController.text.isEmpty || announceContentController.text.isEmpty) return;
    setState(() => isProcessing = true);
    try {
      final response = await http.post(Uri.parse("$baseUrl/manage_announcements.php"), body: {
        "action": "add",
        "title": announceTitleController.text.trim(),
        "content": announceContentController.text.trim(),
        "target": "All",
      });
      if (json.decode(response.body)['status'] == "success") {
        announceTitleController.clear(); announceContentController.clear();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Announcement Posted!"), backgroundColor: Colors.green));
      }
    } finally { setState(() => isProcessing = false); }
  }

  Future<void> _pickAndUploadImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    setState(() => isProcessing = true);
    try {
      var request = http.MultipartRequest('POST', Uri.parse("$baseUrl/upload_slideshow.php"));
      request.headers.addAll(http.authHeaders());
      if (kIsWeb) {
        request.files.add(http.MultipartFile.fromBytes('image', await image.readAsBytes(), filename: image.name));
      } else {
        request.files.add(await http.MultipartFile.fromPath('image', image.path));
      }
      await request.send();
      _fetchSlideshowList();
    } finally { setState(() => isProcessing = false); }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = AppTheme.primaryBlue;

    return Scaffold(
      backgroundColor: AppTheme.backgroundGray,
      appBar: AppBar(
        title: const Text("SuperAdmin Portal", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryBlue, foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async { await http.logout(); if (!context.mounted) return; Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Admin')), (route) => false,
            ); },
          )
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentView, onTap: (index) => setState(() => _currentView = index),
        selectedItemColor: primaryBlue,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.person_add), label: "Enlist"),
          BottomNavigationBarItem(icon: Icon(Icons.group_add), label: "Faculty"),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: "System"),
        ],
      ),
      body: _buildBody(primaryBlue),
    );
  }

  Widget _buildBody(Color primaryBlue) {
    if (_currentView == 0) return _buildEnlistForm();
    if (_currentView == 1) return _buildFacultyForm();
    return _buildSystemSettings(primaryBlue);
  }

  Widget _buildEnlistForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Student Enlistment", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 24),
                  _buildField(firstNameController, "First Name", Icons.person),
                  const SizedBox(height: 10),
                  _buildField(lastNameController, "Last Name", Icons.person),
                  const SizedBox(height: 15),
                  _buildGradeDropdown(),
                  const Divider(height: 50),
                  const Text("Parent Login Credentials", style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                  _buildField(parentNameController, "Parent Full Name", Icons.person_outline),
                  const SizedBox(height: 10),
                  _buildField(parentEmailController, "Parent Email", Icons.email),
                  const Divider(height: 50),
                  _buildField(emailController, "Student Email", Icons.alternate_email),
                  const SizedBox(height: 10),
                  _buildField(passwordController, "Password", Icons.lock, obscure: true),
                  const SizedBox(height: 40),
                  _buildSubmit("ENLIST STUDENT (not connected)", () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Enrollment UI is not connected to the API.")))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFacultyForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Register Faculty", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 24),
                  _buildField(facultyNameController, "Full Name", Icons.badge),
                  const SizedBox(height: 10),
                  _buildField(facultyEmailController, "Email Address", Icons.email),
                  const SizedBox(height: 10),
                  _buildField(facultyPasswordController, "Initial Password", Icons.lock, obscure: true),
                  const SizedBox(height: 15),
                  DropdownButtonFormField<String>(
                    value: selectedFacultyRole,
                    decoration: const InputDecoration(labelText: "Teaching Category", border: OutlineInputBorder()),
                    items: ['Teacher (1-6)', 'Teacher (7-10)', 'Admin'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                    onChanged: (v) => setState(() => selectedFacultyRole = v!),
                  ),
                  const SizedBox(height: 40),
                  _buildSubmit("CREATE ACCOUNT (not connected)", () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Faculty registration UI is not connected to the API.")))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSystemSettings(Color primaryBlue) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Broadcast Announcement", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    const SizedBox(height: 20),
                    _buildField(announceTitleController, "Title", Icons.title),
                    const SizedBox(height: 10),
                    _buildField(announceContentController, "Message", Icons.message, lines: 3),
                    const SizedBox(height: 20),
                    _buildSubmit("POST TO ALL PORTALS", _postAnnouncement),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text("Slideshow Management", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    const SizedBox(height: 15),
                    _buildSubmit("UPLOAD NEW IMAGE", _pickAndUploadImage),
                    const SizedBox(height: 20),
                    ..._slideshowList.map((img) => ListTile(
                      leading: Image.network(img['image_url'], width: 40, errorBuilder: (c,e,s) => const Icon(Icons.broken_image)),
                      title: const Text("Active Slide"),
                      trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () async {
                         await http.post(Uri.parse("$baseUrl/manage_slideshow.php"), body: {"action": "delete", "id": img['id'].toString()});
                         _fetchSlideshowList();
                      }),
                    )),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController ctrl, String label, IconData icon, {bool obscure = false, int lines = 1}) {
    return TextField(controller: ctrl, obscureText: obscure, maxLines: lines, decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon), border: const OutlineInputBorder()));
  }

  Widget _buildGradeDropdown() {
    return DropdownButtonFormField<String>(value: selectedGrade, decoration: const InputDecoration(labelText: "Grade Level", border: OutlineInputBorder()), items: List.generate(10, (i) => (i + 1).toString()).map((v) => DropdownMenuItem(value: v, child: Text("Grade $v"))).toList(), onChanged: (v) => setState(() => selectedGrade = v!));
  }

  Widget _buildSubmit(String text, VoidCallback onPressed) {
    return SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: isProcessing ? null : onPressed, style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryBlue, foregroundColor: Colors.white), child: isProcessing ? const CircularProgressIndicator(color: Colors.white) : Text(text)));
  }
}
