
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:mediscan_ai/Services/firebase_auth.dart';

import 'signup.dart';
import 'dashboard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController emailController =
      TextEditingController();

  final TextEditingController passwordController =
      TextEditingController();

  bool isLoading = false;
  bool isResettingPassword = false;
  bool obscurePassword = true;
  String? socialLoadingProvider;

  // Prevent multiple authentication actions from running simultaneously.
  bool get isBusy =>
      isLoading || isResettingPassword || socialLoadingProvider != null;

  // =====================================================
  // MEDISCAN THEME COLORS
  // =====================================================

  static const Color navy = Color(0xFF102F50);
  static const Color blue = Color(0xFF1676D8);
  static const Color cyan = Color(0xFF38B2E9);
  static const Color teal = Color(0xFF13A8AE);
  static const Color background = Color(0xFFF3F8FE);
  static const Color border = Color(0xFFD8E7F6);
  static const Color grey = Color(0xFF71839B);

  // =====================================================
  // EMAIL VALIDATION
  // =====================================================

  bool isValidEmail(String email) {
    final emailRegex = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    return emailRegex.hasMatch(email);
  }

  // =====================================================
  // LOGIN FUNCTION
  // =====================================================

  Future<void> loginUser() async {
    if (isBusy) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      await AuthService().login(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      if (!mounted) return;

      _showMessage('Login successful.');
      _navigateToHome();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String errorMessage = 'Login Failed';

      switch (e.code) {
        case 'user-not-found':
          errorMessage = 'No user found with this email';
          break;
        case 'wrong-password':
          errorMessage = 'Incorrect password';
          break;
        case 'invalid-email':
          errorMessage = 'Invalid email address';
          break;
        case 'invalid-credential':
          errorMessage = 'Invalid email or password';
          break;
        case 'user-disabled':
          errorMessage = 'This account has been disabled';
          break;
        case 'too-many-requests':
          errorMessage = 'Too many attempts. Try again later';
          break;
        case 'network-request-failed':
          errorMessage = 'Network error. Check your connection';
          break;
        default:
          errorMessage = 'Login failed. Please try again';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      debugPrint('Login Error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('An unexpected error occurred'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }


  // =====================================================
  // GOOGLE / APPLE SIGN-IN
  // =====================================================

  Future<void> signInWithSocial({required bool useGoogle}) async {
    if (isBusy) return;

    final providerName = useGoogle ? 'Google' : 'Apple';
    setState(() => socialLoadingProvider = providerName);

    try {
      final authService = AuthService();

      // Web Google login uses Firebase popup authentication.
      // The account chooser is requested by AuthService.

      final UserCredential? credential = useGoogle
          ? await authService.signInWithGoogle()
          : await authService.signInWithApple();

      if (!mounted) return;
      if (credential == null) {
        _showMessage('$providerName sign-in was cancelled.');
        return;
      }

      _showMessage('Signed in with $providerName successfully.');
      _navigateToHome();
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('[MEDISCAN LOGIN][$providerName AUTH ERROR] code=${e.code}; message=${e.message}\\n$stackTrace');
      if (!mounted) return;
      _showMessage('$providerName sign-in failed [${e.code}]: ${e.message ?? 'No details returned'}', isError: true);
    } on FirebaseException catch (e, stackTrace) {
      debugPrint('[MEDISCAN LOGIN][$providerName FIRESTORE ERROR] plugin=${e.plugin}; code=${e.code}; message=${e.message}\\n$stackTrace');
      if (!mounted) return;
      _showMessage('$providerName authentication succeeded, but the MediScan profile could not be saved [${e.code}]: ${e.message ?? 'No details returned'}. Check Firestore rules.', isError: true);
    } catch (e, stackTrace) {
      debugPrint('[MEDISCAN LOGIN][$providerName UNEXPECTED ERROR] type=${e.runtimeType}; error=$e\\n$stackTrace');
      if (!mounted) return;
      _showMessage('$providerName sign-in error (${e.runtimeType}): $e', isError: true);
    } finally {
      if (mounted) setState(() => socialLoadingProvider = null);
    }
  }

  // =====================================================
  // NAVIGATION / MESSAGES
  // =====================================================

  void _navigateToHome() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const HomeScreen(),
      ),
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // =====================================================
  // FORGOT PASSWORD
  // =====================================================

  Future<void> resetPassword() async {
    if (isBusy) return;

    final email = emailController.text.trim();

    if (email.isEmpty || !isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter a valid email address first',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      isResettingPassword = true;
    });

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'If an account exists, a password reset email will be sent.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String errorMessage;

      switch (e.code) {
        case 'invalid-email':
          errorMessage = 'Invalid email address';
          break;
        case 'user-not-found':
          errorMessage = 'No account found with this email';
          break;
        case 'too-many-requests':
          errorMessage = 'Too many requests. Try again later';
          break;
        case 'network-request-failed':
          errorMessage = 'Network error. Check your connection';
          break;
        default:
          errorMessage = 'Unable to send reset email. Try again';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      debugPrint('Password Reset Error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Something went wrong. Please try again'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isResettingPassword = false;
        });
      }
    }
  }

  // =====================================================
  // DISPOSE
  // =====================================================

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: Column(
                  children: [
                    _buildHero(),

                    Transform.translate(
                      offset: const Offset(0, -3),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                        ),
                        child: _buildLoginCard(),
                      ),
                    ),

                    const SizedBox(height: 23),

                    _buildFooter(),

                    const SizedBox(height: 18),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // =====================================================
  // HERO SECTION
  // =====================================================

  Widget _buildHero() {
    return SizedBox(
      height: 285,
      width: double.infinity,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: HeroBackgroundPainter(),
            ),
          ),

          // BRANDING
          Positioned(
            top: 27,
            left: 23,
            child: Row(
              children: [
                Container(
                  width: 76,
                  height: 76,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(color: border),
                  ),
                  child: Image.asset(
                    'assets/images/logo.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) {
                      return const Icon(
                        Icons.medical_services_rounded,
                        color: blue,
                        size: 42,
                      );
                    },
                  ),
                ),

                const SizedBox(width: 12),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: const TextSpan(
                        children: [
                          TextSpan(
                            text: 'MediScan',
                            style: TextStyle(
                              color: navy,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                            ),
                          ),
                          TextSpan(
                            text: 'AI',
                            style: TextStyle(
                              color: teal,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Intelligent Healthcare',
                      style: TextStyle(
                        fontSize: 13,
                        color: grey,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // WELCOME TEXT
          const Positioned(
            left: 24,
            top: 150,
            width: 210,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome Back!',
                  style: TextStyle(
                    color: navy,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                  ),
                ),
                SizedBox(height: 13),
                Text(
                  'Sign in to continue your health analysis journey',
                  style: TextStyle(
                    color: grey,
                    fontSize: 15,
                    height: 1.65,
                  ),
                ),
              ],
            ),
          ),

          // MEDICAL SHIELD
          Positioned(
            right: 4,
            top: 105,
            width: 205,
            height: 178,
            child: CustomPaint(
              painter: MedicalShieldPainter(),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // LOGIN CARD
  // =====================================================

  Widget _buildLoginCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(23, 27, 23, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: border,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF477EAF).withOpacity(0.10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Login to your account',
              style: TextStyle(
                fontSize: 21,
                color: navy,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),

            const SizedBox(height: 27),

            _fieldLabel('Email Address'),

            const SizedBox(height: 10),

            TextFormField(
              controller: emailController,
              enabled: !isBusy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              decoration: _fieldDecoration(
                hint: 'Enter your email',
                icon: Icons.mail_outline_rounded,
                suffix: const Icon(
                  Icons.person_outline_rounded,
                  color: grey,
                  size: 25,
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter email';
                }

                if (!isValidEmail(value.trim())) {
                  return 'Enter a valid email';
                }

                return null;
              },
            ),

            const SizedBox(height: 22),

            _fieldLabel('Password'),

            const SizedBox(height: 10),

            TextFormField(
              controller: passwordController,
              enabled: !isBusy,
              obscureText: obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [
                AutofillHints.password,
              ],
              onFieldSubmitted: (_) {
                if (!isBusy) loginUser();
              },
              decoration: _fieldDecoration(
                hint: 'Enter your password',
                icon: Icons.lock_outline_rounded,
                suffix: IconButton(
                  onPressed: isBusy
                      ? null
                      : () {
                          setState(() {
                            obscurePassword = !obscurePassword;
                          });
                        },
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: grey,
                    size: 24,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter password';
                }

                if (value.length < 6) {
                  return 'Password must be at least 6 characters';
                }

                return null;
              },
            ),

            // FORGOT PASSWORD
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: isBusy ? null : resetPassword,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  foregroundColor: blue,
                ),
                child: Text(
                  isResettingPassword
                      ? 'Sending reset email...'
                      : 'Forgot Password?',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            // Firebase Authentication keeps the user signed in on mobile
            // until the user explicitly signs out.
            const Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: teal,
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Your session stays active until you sign out.',
                    style: TextStyle(
                      fontSize: 12,
                      color: grey,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 19),

            _buildLoginButton(),

            const SizedBox(height: 26),

            // DIVIDER
            Row(
              children: [
                const Expanded(
                  child: Divider(
                    color: border,
                    thickness: 1,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'or continue with',
                    style: TextStyle(
                      color: grey,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Expanded(
                  child: Divider(
                    color: border,
                    thickness: 1,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 23),

            // SOCIAL BUTTONS
            Row(
              children: [
                Expanded(
                  child: _socialButton(isGoogle: true),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _socialButton(isGoogle: false),
                ),
              ],
            ),

            const SizedBox(height: 29),

            // SIGNUP
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Flexible(
                  child: Text(
                    "Don't have an account?",
                    style: TextStyle(
                      color: grey,
                      fontSize: 13,
                    ),
                  ),
                ),

                TextButton(
                  onPressed: isBusy
                      ? null
                      : () async {
                          final result = await Navigator.push<SignupReturn>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SignupScreen(),
                            ),
                          );

                          if (!mounted || result == null) return;

                          emailController.text = result.email;
                          _showMessage(
                            result.message,
                            isError: !result.profileSaved,
                          );
                        },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.only(left: 5),
                  ),
                  child: const Text(
                    'Sign Up',
                    style: TextStyle(
                      color: blue,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // FIELD LABEL
  // =====================================================

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xFF596B82),
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // =====================================================
  // INPUT DECORATION
  // =====================================================

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    required Widget suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: grey,
        fontSize: 14,
      ),
      prefixIcon: Padding(
        padding: const EdgeInsets.all(7),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFEAF4FF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: blue,
            size: 23,
          ),
        ),
      ),
      prefixIconConstraints: const BoxConstraints(
        minWidth: 55,
        minHeight: 48,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 17,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: border,
          width: 1.4,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: blue,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Colors.redAccent,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Colors.redAccent,
          width: 1.5,
        ),
      ),
    );
  }

  // =====================================================
  // LOGIN BUTTON
  // =====================================================

  Widget _buildLoginButton() {
    return Container(
      height: 59,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF1265D7),
            Color(0xFF36A8E8),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: blue.withOpacity(0.22),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: isBusy ? null : loginUser,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 24,
                  ),
                  SizedBox(width: 13),
                  Text(
                    'Login',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // =====================================================
  // GOOGLE / APPLE BUTTONS
  // =====================================================

  Widget _socialButton({required bool isGoogle}) {
    final providerName = isGoogle ? 'Google' : 'Apple';
    final isProviderLoading = socialLoadingProvider == providerName;

    return OutlinedButton(
      onPressed: isBusy
          ? null
          : () => signInWithSocial(useGoogle: isGoogle),
      style: OutlinedButton.styleFrom(
        foregroundColor: navy,
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 5,
        ),
        side: const BorderSide(
          color: Color(0xFFDCE3EA),
          width: 1.3,
        ),
        disabledForegroundColor: grey,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isProviderLoading)
            const SizedBox(
              width: 19,
              height: 19,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (isGoogle)
            const Text(
              'G',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF4285F4),
              ),
            )
          else
            const SizedBox(
              width: 25,
              height: 25,
              child: CustomPaint(
                painter: AppleLogoPainter(),
              ),
            ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              isProviderLoading
                  ? 'Connecting...'
                  : 'Continue with $providerName',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // FOOTER
  // =====================================================

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.verified_user_outlined,
                color: blue,
                size: 19,
              ),
              SizedBox(width: 9),
              Flexible(
                child: Text(
                  'Your health data is 100% secure and private',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: grey,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          Wrap(
            alignment: WrapAlignment.center,
            children: [
              const Text(
                'By continuing, you agree to our ',
                style: TextStyle(
                  color: grey,
                  fontSize: 11,
                ),
              ),
              const Text(
                'Terms of Service',
                style: TextStyle(
                  color: blue,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Text(
                ' and ',
                style: TextStyle(
                  color: grey,
                  fontSize: 11,
                ),
              ),
              const Text(
                'Privacy Policy',
                style: TextStyle(
                  color: blue,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =====================================================
// HERO BACKGROUND PAINTER
// =====================================================

class HeroBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFF8FBFF),
          Color(0xFFEAF5FF),
          Color(0xFFDCEEFF),
        ],
      ).createShader(Offset.zero & size);

    canvas.drawRect(
      Offset.zero & size,
      paint,
    );

    final dots = Paint()
      ..color = const Color(0xFF70B9F0).withOpacity(0.6);

    canvas.drawCircle(
      Offset(size.width * 0.64, size.height * 0.12),
      3,
      dots,
    );

    canvas.drawCircle(
      Offset(size.width * 0.80, size.height * 0.20),
      2.5,
      dots,
    );

    canvas.drawCircle(
      Offset(size.width * 0.55, size.height * 0.72),
      3,
      dots,
    );

    final wave = Path()
      ..moveTo(size.width * 0.50, size.height)
      ..quadraticBezierTo(
        size.width * 0.75,
        size.height * 0.65,
        size.width,
        size.height * 0.72,
      );

    canvas.drawPath(
      wave,
      Paint()
        ..color = const Color(0xFF9DD4FA).withOpacity(0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =====================================================
// CUSTOM MEDICAL SHIELD
// =====================================================

class MedicalShieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width * 0.51,
      size.height * 0.49,
    );

    // BACKGROUND GLOW
    canvas.drawCircle(
      center,
      size.width * 0.42,
      Paint()
        ..color = const Color(0xFFB9DFFF).withOpacity(0.35)
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          25,
        ),
    );

    // SHIELD
    final shield = Path()
      ..moveTo(size.width * 0.50, size.height * 0.04)
      ..lineTo(size.width * 0.91, size.height * 0.23)
      ..lineTo(size.width * 0.88, size.height * 0.62)
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 0.85,
        size.width * 0.50,
        size.height * 0.99,
      )
      ..quadraticBezierTo(
        size.width * 0.18,
        size.height * 0.85,
        size.width * 0.12,
        size.height * 0.62,
      )
      ..lineTo(size.width * 0.09, size.height * 0.23)
      ..close();

    canvas.drawShadow(
      shield,
      const Color(0xFF1676C8).withOpacity(0.25),
      13,
      true,
    );

    canvas.drawPath(
      shield,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFCEE8FF),
            Color(0xFF8CC8F5),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      shield,
      Paint()
        ..color = const Color(0xFF5AA9E9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // MEDICAL PLUS HORIZONTAL
    final plusHorizontal = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: size.width * 0.72,
        height: size.height * 0.34,
      ),
      const Radius.circular(12),
    );

    canvas.drawRRect(
      plusHorizontal,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFF8CD8FF),
            Color(0xFF1378D8),
          ],
        ).createShader(Offset.zero & size),
    );

    // MEDICAL PLUS VERTICAL
    final plusVertical = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: size.width * 0.30,
        height: size.height * 0.76,
      ),
      const Radius.circular(12),
    );

    canvas.drawRRect(
      plusVertical,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFF91DBFF),
            Color(0xFF1676D8),
          ],
        ).createShader(Offset.zero & size),
    );

    // ECG LINE
    final ecg = Path()
      ..moveTo(size.width * 0.20, size.height * 0.50)
      ..lineTo(size.width * 0.37, size.height * 0.50)
      ..lineTo(size.width * 0.44, size.height * 0.39)
      ..lineTo(size.width * 0.49, size.height * 0.63)
      ..lineTo(size.width * 0.56, size.height * 0.33)
      ..lineTo(size.width * 0.62, size.height * 0.52)
      ..lineTo(size.width * 0.81, size.height * 0.52);

    canvas.drawPath(
      ecg,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.7
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // ORBIT RING
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(
          size.width * 0.51,
          size.height * 0.53,
        ),
        width: size.width * 1.12,
        height: size.height * 0.24,
      ),
      Paint()
        ..color = const Color(0xFF8CC8F5).withOpacity(0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    // SMALL MEDICAL ICONS
    _drawSmallIcon(
      canvas,
      Offset(size.width * 0.13, size.height * 0.13),
      true,
    );

    _drawSmallIcon(
      canvas,
      Offset(size.width * 0.87, size.height * 0.05),
      false,
    );

    _drawSmallIcon(
      canvas,
      Offset(size.width * 0.19, size.height * 0.90),
      false,
    );
  }

  void _drawSmallIcon(
    Canvas canvas,
    Offset position,
    bool heart,
  ) {
    canvas.drawCircle(
      position,
      16,
      Paint()..color = Colors.white,
    );

    canvas.drawCircle(
      position,
      16,
      Paint()
        ..color = const Color(0xFFB7DDF9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    if (heart) {
      final path = Path()
        ..moveTo(position.dx - 7, position.dy - 2)
        ..cubicTo(
          position.dx - 10,
          position.dy - 10,
          position.dx,
          position.dy - 8,
          position.dx,
          position.dy - 3,
        )
        ..cubicTo(
          position.dx,
          position.dy - 8,
          position.dx + 10,
          position.dy - 10,
          position.dx + 7,
          position.dy - 2,
        )
        ..lineTo(position.dx, position.dy + 8)
        ..close();

      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFF1676C8),
      );
    } else {
      canvas.drawCircle(
        position,
        5,
        Paint()..color = const Color(0xFF1676C8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =====================================================
// CUSTOM APPLE LOGO - NO EXTERNAL PACKAGE REQUIRED
// =====================================================

class AppleLogoPainter extends CustomPainter {
  const AppleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;

    final apple = Path();

    // Main apple body
    apple.moveTo(size.width * 0.50, size.height * 0.32);

    apple.cubicTo(
      size.width * 0.39,
      size.height * 0.19,
      size.width * 0.13,
      size.height * 0.24,
      size.width * 0.10,
      size.height * 0.53,
    );

    apple.cubicTo(
      size.width * 0.08,
      size.height * 0.76,
      size.width * 0.27,
      size.height * 0.98,
      size.width * 0.40,
      size.height * 0.92,
    );

    apple.cubicTo(
      size.width * 0.47,
      size.height * 0.89,
      size.width * 0.53,
      size.height * 0.89,
      size.width * 0.60,
      size.height * 0.92,
    );

    apple.cubicTo(
      size.width * 0.76,
      size.height * 0.98,
      size.width * 0.94,
      size.height * 0.75,
      size.width * 0.90,
      size.height * 0.52,
    );

    apple.cubicTo(
      size.width * 0.86,
      size.height * 0.29,
      size.width * 0.63,
      size.height * 0.20,
      size.width * 0.50,
      size.height * 0.32,
    );

    apple.close();

    canvas.drawPath(apple, paint);

    // Leaf
    final leaf = Path()
      ..moveTo(size.width * 0.53, size.height * 0.23)
      ..cubicTo(
        size.width * 0.52,
        size.height * 0.10,
        size.width * 0.68,
        size.height * 0.03,
        size.width * 0.79,
        size.height * 0.04,
      )
      ..cubicTo(
        size.width * 0.78,
        size.height * 0.17,
        size.width * 0.67,
        size.height * 0.25,
        size.width * 0.53,
        size.height * 0.23,
      )
      ..close();

    canvas.drawPath(leaf, paint);
  }

  @override
  bool shouldRepaint(covariant AppleLogoPainter oldDelegate) {
    return false;
  }
}
