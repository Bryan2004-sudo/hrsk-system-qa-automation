import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'login_screen.dart';

class PortalSelectionScreen extends StatefulWidget {
  const PortalSelectionScreen({super.key});

  @override
  State<PortalSelectionScreen> createState() => _PortalSelectionScreenState();
}

class _PortalSelectionScreenState extends State<PortalSelectionScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF0D47A1);
    const lightBlue = Color(0xFF1976D2);

    return Scaffold(
      body: Stack(
        children: [
          // Premium Background with Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [primaryBlue, lightBlue],
              ),
            ),
          ),
          
          // Blurred decorative background shapes
          Positioned(
            top: -100,
            right: -100,
            child: _BlurredCircle(
              radius: 220,
              color: Colors.white.withOpacity(0.04),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -50,
            child: _BlurredCircle(
              radius: 180,
              color: Colors.black.withOpacity(0.04),
            ),
          ),
          
          FadeTransition(
            opacity: _fadeAnimation,
            child: SafeArea(
              child: Stack(
                children: [
                  Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // App Branding - LOGO UPDATED
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                kAppLogoPath, 
                                height: 120, 
                                width: 120, 
                                fit: BoxFit.cover,
                                errorBuilder: (c,e,s) => const Icon(Icons.school_rounded, size: 100, color: Colors.white),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            "HRSK SYSTEM",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            "Academic Grading & Monitoring",
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 15, 
                              letterSpacing: 0.5
                            ),
                          ),
                          const SizedBox(height: 32),
                          
                          // Portal Selection Section
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: _buildPortalCard(
                              context,
                              title: "Active Student",
                              subtitle: "Access your grades & monitoring",
                              icon: Icons.school_outlined,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Student')),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: _buildPortalCard(
                              context,
                              title: "Parent Portal",
                              subtitle: "Monitor student progress",
                              icon: Icons.family_restroom_rounded,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Parent')),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            "Please select your portal to continue",
                            style: TextStyle(color: Colors.white54, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Admin Portal link at the lower right edge - ONLY ON WEB
                  if (kIsWeb)
                    Positioned(
                      bottom: 20,
                      right: 20,
                      child: _AdminPortalLink(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const LoginScreen(portalType: 'Admin')),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortalCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 600),
      child: _HoverScaleCard(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 15,
                offset: const Offset(0, 8),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D47A1).withOpacity(0.06),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 36, color: const Color(0xFF0D47A1)),
              ),
              const SizedBox(width: 16),
              Container(
                height: 36,
                width: 1,
                color: Colors.grey[200],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0D47A1),
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.black54.withOpacity(0.5),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 20, color: Color(0xFF0D47A1)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlurredCircle extends StatelessWidget {
  final double radius;
  final Color color;
  const _BlurredCircle({required this.radius, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(color: Colors.transparent),
        ),
      ),
    );
  }
}

class _AdminPortalLink extends StatelessWidget {
  final VoidCallback onTap;
  const _AdminPortalLink({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.7,
      child: Material(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.15)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.admin_panel_settings_rounded, size: 18, color: Colors.white),
                SizedBox(width: 6),
                Text(
                  "Admin",
                  style: TextStyle(
                    fontSize: 13, 
                    color: Colors.white, 
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HoverScaleCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _HoverScaleCard({required this.child, required this.onTap});

  @override
  State<_HoverScaleCard> createState() => _HoverScaleCardState();
}

class _HoverScaleCardState extends State<_HoverScaleCard> {
  double _scale = 1.0;
  double _elevation = 8.0;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() {
        _scale = 1.02;
        _elevation = 16.0;
      }),
      onExit: (_) => setState(() {
        _scale = 1.0;
        _elevation = 8.0;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _scale = 0.98),
        onTapUp: (_) => setState(() => _scale = 1.02),
        onTapCancel: () => setState(() => _scale = 1.0),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _scale,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: _elevation,
                  offset: Offset(0, _elevation / 2),
                )
              ],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
