import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:ren_app/screen/auth/login_screen.dart';
import 'package:ren_app/screen/main_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen ({super.key});

  @override
  State<SplashScreen> createState () => _SplashScreenState ();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _textFadeAnimation;
  late final Animation<Offset> _textSlideAnimation;
  late final Animation<double> _fallbackScaleAnimation;
  late final Animation<double> _indicatorFadeAnimation;

  @override
  void initState () {
    super.initState ();

    // Animation controller para sa mga text at fallback icon entrance
    _controller = AnimationController (
      vsync: this,
      duration: const Duration (milliseconds: 1800),
    );

    // Fallback icon pulsing/scale animation kung sakaling walang Lottie file
    _fallbackScaleAnimation = Tween<double> (begin: 0.75, end: 1.0).animate (
      CurvedAnimation (
        parent: _controller,
        curve: const Interval (0.0, 0.65, curve: Curves.easeOutBack),
      ),
    );

    // Fade-in animation para sa Title at Tagline
    _textFadeAnimation = Tween<double> (begin: 0.0, end: 1.0).animate (
      CurvedAnimation (
        parent: _controller,
        curve: const Interval (0.30, 0.80, curve: Curves.easeOut),
      ),
    );

    // Slide-up animation para sa Title at Tagline
    _textSlideAnimation =
        Tween<Offset> (begin: const Offset (0, 0.30), end: Offset.zero).animate (
      CurvedAnimation (
        parent: _controller,
        curve: const Interval (0.30, 0.80, curve: Curves.easeOutCubic),
      ),
    );

    // Fade-in para sa loading indicator at version footer sa ilalim
    _indicatorFadeAnimation = Tween<double> (begin: 0.0, end: 1.0).animate (
      CurvedAnimation (
        parent: _controller,
        curve: const Interval (0.60, 1.0, curve: Curves.easeIn),
      ),
    );

    _controller.forward ();
    _startInitialization ();
  }

  // 3-segundong timer bago mag-navigate sa Auth state
  Future<void> _startInitialization () async {
    await Future.delayed (const Duration (seconds: 3));

    if (!mounted) return;

    // Tingnan kung naka-sign in na ang user sa Firebase Auth
    final currentUser = FirebaseAuth.instance.currentUser;
    final Widget destination = currentUser != null
        ? const MainShell ()
        : const LoginScreen ();

    Navigator.of (context).pushReplacement (
      PageRouteBuilder (
        pageBuilder: (context, animation, secondaryAnimation) => destination,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition (opacity: animation, child: child);
        },
        transitionDuration: const Duration (milliseconds: 550),
      ),
    );
  }

  @override
  void dispose () {
    _controller.dispose ();
    super.dispose ();
  }

  // Animated Storefront fallback widget kung wala pa ang Lottie JSON file
  Widget _buildStorefrontFallback () {
    return ScaleTransition (
      scale: _fallbackScaleAnimation,
      child: Container (
        width: 110,
        height: 110,
        decoration: BoxDecoration (
          gradient: const LinearGradient (
            colors: [Color (0xFFF25A44), Color (0xFFE5412A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular (28),
          boxShadow: [
            BoxShadow (
              color: const Color (0xFFE5412A).withValues (alpha: 0.35),
              blurRadius: 22,
              offset: const Offset (0, 8),
            ),
          ],
        ),
        child: const Center (
          child: Icon (
            Icons.storefront_rounded,
            color: Colors.white,
            size: 56,
          ),
        ),
      ),
    );
  }

  @override
  Widget build (BuildContext context) {
    final theme = Theme.of (context);
    final primaryColor = theme.colorScheme.primary;

    return PopScope (
      canPop: false,
      child: Scaffold (
        backgroundColor: Colors.white,
        body: Container (
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration (
            gradient: LinearGradient (
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white,
                Color (0xFFFDF7F6),
                Color (0xFFF7F9FD),
              ],
            ),
          ),
          child: SafeArea (
            child: Column (
              children: [
                const Spacer (flex: 3),

                // Lottie Animation na may errorBuilder fallback
                SizedBox (
                  width: 220,
                  height: 220,
                  child: Lottie.asset (
                    'assets/lottie/splash_store.json',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      // Fallback kapag wala pa ang splash_store.json sa assets
                      return _buildStorefrontFallback ();
                    },
                  ),
                ),

                const SizedBox (height: 24),

                // Animated App Name at Tagline (Fade-in at Slide-up)
                FadeTransition (
                  opacity: _textFadeAnimation,
                  child: SlideTransition (
                    position: _textSlideAnimation,
                    child: Column (
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text (
                          'Kuenta',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.raleway (
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: const Color (0xFF1E293B),
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox (height: 6),
                        Text (
                          'Smart Inventory & Warehouse Hub',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.raleway (
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: const Color (0xFF64748B),
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const Spacer (flex: 3),

                // Loading Indicator at Version Footer sa ibaba
                FadeTransition (
                  opacity: _indicatorFadeAnimation,
                  child: Column (
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox (
                        width: 48,
                        height: 3.5,
                        child: ClipRRect (
                          borderRadius: BorderRadius.circular (4),
                          child: LinearProgressIndicator (
                            backgroundColor: const Color (0xFFE2E8F0),
                            valueColor: AlwaysStoppedAnimation<Color> (
                              primaryColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox (height: 16),
                      Text (
                        'v1.0.0',
                        style: GoogleFonts.raleway (
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color (0xFF94A3B8),
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox (height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
