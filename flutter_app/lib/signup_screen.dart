import 'package:flutter/material.dart';
import 'qa_http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;

class SignupScreen extends StatefulWidget {
  final String defaultRole;
  const SignupScreen({super.key, required this.defaultRole});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  
  late String selectedRole;
  String selectedGrade = '1'; // Default grade for signup
  bool isLoading = false;
  bool _obscurePassword = true;

  String get registerUrl => http.baseUrl + '/register.php';

  @override
  void initState() {
    super.initState();
    selectedRole = widget.defaultRole == 'Teacher (7-10)' ? 'Teacher (7-10)' : 'Teacher (1-6)';
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();

    super.dispose();
  }

  Future<void> _handleSignup() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text.trim();


    if (name.isEmpty || email.isEmpty || password.length < 12) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill all fields (Password min 12 chars)")),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final response = await http.post(
        Uri.parse(registerUrl),
        body: {
          "name": name,
          "email": email,
          "password": password,
          "role": selectedRole,
          "grade_level": selectedGrade, // Added grade level to request
        },
      );

      if (!mounted) return;
      final data = json.decode(response.body);

      if (data['status'] == "success") {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Account created! Pending Admin approval."), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message']), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Connection Error: $e")));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF0D47A1);
    final isStudentPortal = widget.defaultRole == 'Student/Parent';

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(isStudentPortal ? "Student Registration" : "Staff Registration", style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryBlue))
          : Center(
              child: SingleChildScrollView(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 500),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  child: Card(
                    elevation: 10,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(isStudentPortal ? Icons.school : Icons.admin_panel_settings, size: 64, color: primaryBlue),
                          const SizedBox(height: 16),
                          const Text("Create Account", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: primaryBlue)),
                          const SizedBox(height: 32),
                          
                          TextField(
                            controller: nameController,
                            decoration: InputDecoration(
                              labelText: "Full Name",
                              prefixIcon: const Icon(Icons.person_outline, color: primaryBlue),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                          ),
                          const SizedBox(height: 20),

                          TextField(
                            controller: emailController,
                            decoration: InputDecoration(
                              labelText: "Email Address",
                              prefixIcon: const Icon(Icons.email_outlined, color: primaryBlue),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                          ),
                          const SizedBox(height: 20),
                          
                          TextField(
                            controller: passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: "Password",
                              prefixIcon: const Icon(Icons.lock_outline, color: primaryBlue),
                              suffixIcon: IconButton(
                                icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                          ),
                          
                          const SizedBox(height: 20),

                          // NEW: Grade Level Dropdown for Students
                          if (isStudentPortal) ...[
                            DropdownButtonFormField<String>(
                              value: selectedGrade,
                              decoration: InputDecoration(
                                labelText: "Select Your Grade Level",
                                prefixIcon: const Icon(Icons.grade_outlined, color: primaryBlue),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                              ),
                              items: List.generate(10, (i) => (i + 1).toString()).map((val) {
                                return DropdownMenuItem(value: val, child: Text("Grade $val"));
                              }).toList(),
                              onChanged: (value) => setState(() => selectedGrade = value!),
                            ),
                          ],

                          if (!isStudentPortal) ...[
                            DropdownButtonFormField<String>(
                              initialValue: selectedRole,
                              decoration: InputDecoration(
                                labelText: "Select Staff Role",
                                prefixIcon: const Icon(Icons.badge_outlined, color: primaryBlue),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                              ),
                              items: ['Teacher (1-6)', 'Teacher (7-10)'].map((role) {
                                return DropdownMenuItem(value: role, child: Text(role));
                              }).toList(),
                              onChanged: (value) => setState(() => selectedRole = value!),
                            ),
                          ],
                          
                          const SizedBox(height: 40),
                          
                          SizedBox(
                            width: double.infinity,
                            height: 55,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFFD600),
                                foregroundColor: primaryBlue,
                                elevation: 5,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                              ),
                              onPressed: _handleSignup,
                              child: const Text("SIGN UP", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
