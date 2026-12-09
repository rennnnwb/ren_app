import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:ren_app/screen/auth/register_screen.dart';
import 'package:ren_app/screen/main_shell.dart';
import 'package:ren_app/services/notification_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // ───────────── Controllers ─────────────
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  // ───────────── State ─────────────
  bool isLoading = false;
  bool hidePassword = true;
  bool rememberMe = true;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // ───────────── Helpers ─────────────
  void showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ───────────── Actions ─────────────
  Future<void> login() async {
    String input = emailController.text.trim();
    final password = passwordController.text;

    if (input.isEmpty || password.isEmpty) {
      showMessage('Please fill in all fields');
      return;
    }

    setState(() => isLoading = true);
    try {
      String email = input;

      // Support username / store ID / phone without '@'
      if (!email.contains('@')) {
        try {
          final query = await FirebaseFirestore.instance
              .collection('users')
              .where('name', isEqualTo: input)
              .limit(1)
              .get();

          if (query.docs.isNotEmpty) {
            email = query.docs.first.data()['email'] ?? input;
          } else {
            email = '$input@tindahan.com';
          }
        } catch (_) {
          email = '$input@tindahan.com';
        }
      }

      await FirebaseAuth.instance.signInWithEmailAndPassword (
        email: email,
        password: password,
      );

      await NotificationService.instance.saveFcmToken ();

      if (!mounted) return;
      Navigator.of (context).pushAndRemoveUntil (
        MaterialPageRoute (builder: (_) => const MainShell ()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      debugPrint ('LOGIN ERROR: [${e.code}] ${e.message}');
      showMessage ('[${e.code}] ${e.message ?? 'Login failed'}');
    } catch (e) {
      debugPrint ('LOGIN ERROR: $e');
      showMessage ('Failed: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // ───────────── Custom UI Widgets ─────────────
  Widget pillInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    String? prefixText,
  }) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: Alignment.center,
      child: Row(
        children: [
          Icon(
            prefixIcon,
            color: const Color(0xFFF05D49),
            size: 20,
          ),
          const SizedBox(width: 12),
          if (prefixText != null)
            Text(
              prefixText,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscureText,
              keyboardType: keyboardType,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF1E293B),
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                hintText: hintText,
                hintStyle: const TextStyle(
                  color: Color(0xFF9EABB8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ),
          ?suffixIcon,
        ],
      ),
    );
  }

  Widget pillButton({required String text, required VoidCallback onPressed}) {
    return Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF25A44), Color(0xFFE5412A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE5412A).withValues(alpha: 0.38),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: isLoading ? null : onPressed,
          child: Center(
            child: isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // ───────────── Views ─────────────
  Widget buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFF56652), Color(0xFFE2432D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE2432D).withValues(alpha: 0.32),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Icon(
            Icons.storefront_rounded,
            color: Colors.white,
            size: 23,
          ),
        ),
        const SizedBox(width: 12),
        const Text(
          'Tindahan',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: Color(0xFFE54734),
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }

  Widget buildSignInForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pillInputField(
          controller: emailController,
          hintText: 'Phone Number or Store ID',
          prefixIcon: Icons.person_outline_rounded,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 16),
        pillInputField(
          controller: passwordController,
          hintText: 'Store PIN',
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: hidePassword,
          suffixIcon: IconButton(
            icon: Icon(
              hidePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: const Color(0xFF9EABB8),
              size: 20,
            ),
            onPressed: () => setState(() => hidePassword = !hidePassword),
          ),
        ),
        const SizedBox(height: 18),
        // Remember me row
        Row(
          children: [
            GestureDetector(
              onTap: () => setState(() => rememberMe = !rememberMe),
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: rememberMe ? const Color(0xFFE84732) : Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFFE84732),
                    width: 1.5,
                  ),
                ),
                child: rememberMe
                    ? const Icon(
                        Icons.check,
                        size: 13,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() => rememberMe = !rememberMe),
              child: const Text(
                'Remember me',
                style: TextStyle(
                  color: Color(0xFF7A8699),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        pillButton(text: 'Sign In', onPressed: login),
        const SizedBox(height: 22),
        Column(
          children: [
            const Text(
              'or',
              style: TextStyle(
                color: Color(0xFF9EABB8),
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                );
              },
              child: const Text(
                'Register a New Account',
                style: TextStyle(
                  color: Color(0xFFE54734),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ───────────── Build ─────────────
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FD),
      body: Stack(
        children: [
          // Top wavy header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: size.height * 0.28,
            child: CustomPaint(
              painter: TopWavesPainter(),
            ),
          ),

          // Bottom wavy footer
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: size.height * 0.19,
            child: CustomPaint(
              painter: BottomWavesPainter(),
            ),
          ),

          // Main form content
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: size.height * 0.12),
                    buildHeader(),
                    const SizedBox(height: 34),
                    buildSignInForm(),
                    SizedBox(height: size.height * 0.08),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────
// CUSTOM WAVE PAINTERS
// ──────────────────────────────────────────────

class TopWavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Layer 1: Back subtle wave
    final path1 = Path();
    path1.moveTo(0, 0);
    path1.lineTo(0, h * 0.65);
    path1.cubicTo(
      w * 0.25, h * 0.90,
      w * 0.45, h * 0.52,
      w * 0.78, h * 0.72,
    );
    path1.cubicTo(
      w * 0.88, h * 0.78,
      w * 0.95, h * 0.74,
      w, h * 0.68,
    );
    path1.lineTo(w, 0);
    path1.close();

    final paint1 = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFA7763), Color(0xFFF15943)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path1, paint1);

    // Layer 2: Translucent mid wave ribbon
    final path2 = Path();
    path2.moveTo(0, 0);
    path2.lineTo(0, h * 0.76);
    path2.cubicTo(
      w * 0.32, h * 0.62,
      w * 0.58, h * 0.94,
      w, h * 0.64,
    );
    path2.lineTo(w, 0);
    path2.close();

    final paint2 = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          const Color(0xFFE6422C).withValues(alpha: 0.45),
          const Color(0xFFFA7A66).withValues(alpha: 0.2),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path2, paint2);

    // Layer 3: Prominent front wave
    final path3 = Path();
    path3.moveTo(0, 0);
    path3.lineTo(0, h * 0.84);
    path3.cubicTo(
      w * 0.28, h * 0.98,
      w * 0.62, h * 0.68,
      w, h * 0.82,
    );
    path3.lineTo(w, 0);
    path3.close();

    final paint3 = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFF15943),
          Color(0xFFE4432E),
          Color(0xFFD83824),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path3, paint3);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BottomWavesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Layer 1: Back lighter wave
    final path1 = Path();
    path1.moveTo(0, h);
    path1.lineTo(0, h * 0.58);
    path1.cubicTo(
      w * 0.25, h * 0.22,
      w * 0.5, h * 0.68,
      w * 0.76, h * 0.26,
    );
    path1.cubicTo(
      w * 0.88, h * 0.12,
      w * 0.95, h * 0.32,
      w, h * 0.46,
    );
    path1.lineTo(w, h);
    path1.close();

    final paint1 = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          const Color(0xFFF66B57).withValues(alpha: 0.5),
          const Color(0xFFFA8775).withValues(alpha: 0.38),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path1, paint1);

    // Layer 2: Main vibrant front wave
    final path2 = Path();
    path2.moveTo(0, h);
    path2.lineTo(0, h * 0.72);
    path2.cubicTo(
      w * 0.18, h * 0.50,
      w * 0.38, h * 0.84,
      w * 0.62, h * 0.56,
    );
    path2.cubicTo(
      w * 0.76, h * 0.34,
      w * 0.88, h * 0.38,
      w, h * 0.60,
    );
    path2.lineTo(w, h);
    path2.close();

    final paint2 = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          Color(0xFFE2432E),
          Color(0xFFEF5641),
          Color(0xFFF56652),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path2, paint2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
