import 'package:flutter/material.dart';
import 'qa_http.dart' as http;
import 'dart:convert';
import 'app_theme.dart';
import 'student_dashboard.dart';
import 'teacher_dashboard.dart';
import 'admin_dashboard.dart';
import 'super_admin_dashboard.dart';
import 'parent_dashboard.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

const String kAppLogoPath = 'assets/images/holy_logo.jpg';

class LoginScreen extends StatefulWidget {
  final String portalType;
  const LoginScreen({super.key, required this.portalType});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final FocusNode passwordFocusNode = FocusNode();
  
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  bool isLoading = false;
  bool _obscurePassword = true;
  String? emailError;
  String? passwordError;

  String get apiUrl => http.baseUrl + '/login.php';

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(parent: _animationController, curve: Curves.easeIn);
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero)
        .animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic));
    
    _animationController.forward();
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    passwordFocusNode.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _signInWithPHP() async {
    setState(() {
      emailError = emailController.text.trim().isEmpty ? "Enter your email" : null;
      passwordError = passwordController.text.trim().isEmpty ? "Enter your password" : null;
    });

    if (emailError != null || passwordError != null) return;
    setState(() => isLoading = true);

    try {
      var response = await http.post(
        Uri.parse(apiUrl),
        body: {"email": emailController.text.trim(), "password": passwordController.text},
      );

      if (!mounted) return;
      var data = json.decode(response.body);

      if (data['status'] == "success") {
        var user = data['user'];
        String role = user['role'] ?? "";
        
        final token = data['access_token'];
        if (token is! String || token.length != 64) throw Exception('Invalid session response');
        http.token = token;
        final valid = (widget.portalType == 'Student' && role == 'Student/Parent') || (widget.portalType == 'Parent' && role == 'Parent') || (widget.portalType == 'Admin' && (role == 'Admin' || role == 'SuperAdmin' || role.startsWith('Teacher')));
        if (!valid) {
          await http.logout();
          if (mounted) setState(() { emailError = 'Invalid account for this portal.'; });
          return;
        }
        if (mounted) {
          Widget nextScreen;
          if (role == "SuperAdmin") {
            nextScreen = const SuperAdminDashboard();
          } else if (role == "Admin") {
            nextScreen = const AdminDashboard();
          } else if (role.toLowerCase().contains("teacher")) {
            nextScreen = TeacherDashboard(userData: user);
          } else if (role == "Parent") {
            nextScreen = ParentDashboard(userData: user);
          } else {
            nextScreen = StudentDashboard(userData: user);
          }
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => nextScreen));
        }
      } else {
        setState(() => passwordError = data['message']);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundGray,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const BackButton(color: Colors.white),
      ),
      body: Stack(
        children: [
          // Background Gradient Header
          Container(
            height: MediaQuery.of(context).size.height * 0.45,
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primaryBlue, Color(0xFF1E40AF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(100)),
            ),
          ),
          
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 450),
                    child: Card(
                      elevation: 12,
                      shadowColor: Colors.black26,
                      child: Padding(
                        padding: const EdgeInsets.all(40),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Hero(
                              tag: 'app_logo',
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.asset(
                                  kAppLogoPath,
                                  height: 100,
                                  width: 100,
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, s) => const Icon(Icons.school, size: 80, color: AppTheme.primaryBlue),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              "${widget.portalType} Portal",
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryBlue,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              "Sign in to manage your records",
                              style: TextStyle(color: AppTheme.textLight),
                            ),
                            const SizedBox(height: 40),
                            
                            TextField(
                              controller: emailController,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: "Email Address",
                                errorText: emailError,
                                prefixIcon: const Icon(Icons.email_outlined, color: AppTheme.primaryBlue),
                              ),
                            ),
                            const SizedBox(height: 20),
                            
                            TextField(
                              controller: passwordController,
                              obscureText: _obscurePassword,
                              focusNode: passwordFocusNode,
                              onSubmitted: (_) => _signInWithPHP(),
                              decoration: InputDecoration(
                                labelText: "Password",
                                errorText: passwordError,
                                prefixIcon: const Icon(Icons.lock_outline, color: AppTheme.primaryBlue),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                            const SizedBox(height: 40),
                            
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: isLoading ? null : _signInWithPHP,
                                child: isLoading 
                                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryBlue))
                                    : const Text("LOGIN"),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
