import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:mediscan_ai/Services/firebase_auth.dart';


/// Result returned to LoginScreen after a registration attempt has created
/// a Firebase Authentication account.
class SignupReturn {
  const SignupReturn({
    required this.email,
    required this.profileSaved,
    required this.message,
  });

  final String email;
  final bool profileSaved;
  final String message;
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  bool isLoading = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool acceptedTerms = false;
  String? socialLoadingProvider;

  static const Color navy = Color(0xFF102D55);
  static const Color blue = Color(0xFF1676E8);
  static const Color teal = Color(0xFF20B8B5);
  static const Color pageBackground = Color(0xFFF3F8FF);

  Future<void> signupUser() async {
    FocusScope.of(context).unfocus();
    if (isLoading || socialLoadingProvider != null) return;
    if (!_formKey.currentState!.validate()) return;

    if (!acceptedTerms) {
      _showMessage('Please agree to the Terms of Service and Privacy Policy.');
      return;
    }

    final email = emailController.text.trim();
    setState(() => isLoading = true);

    try {
      debugPrint('[MEDISCAN SIGNUP] Step 1: Creating Firebase Auth account.');
      final credential = await AuthService().signup(
        name: nameController.text.trim(),
        email: email,
        password: passwordController.text,
      );

      final user = credential.user;
      if (user == null) {
        throw FirebaseAuthException(
          code: 'user-not-created',
          message: 'Firebase did not return a user after account creation.',
        );
      }

      debugPrint('[MEDISCAN SIGNUP] Step 2: Auth account and Firestore profile saved. uid=${user.uid}');
      try {
        await FirebaseAuth.instance.signOut();
        debugPrint('[MEDISCAN SIGNUP] Signed out after registration; manual login is required.');
      } catch (e, stackTrace) {
        // Auth account and profile already exist. Do not misreport signup as failed.
        debugPrint('[MEDISCAN SIGNUP] Sign-out warning: $e\\n$stackTrace');
      }

      if (!mounted) return;
      Navigator.of(context).pop<SignupReturn>(
        SignupReturn(
          email: email,
          profileSaved: true,
          message: 'Account created successfully. Please sign in with your email and password.',
        ),
      );
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('[MEDISCAN SIGNUP][AUTH ERROR] code=${e.code}; message=${e.message}\\n$stackTrace');
      if (!mounted) return;

      if (e.code == 'profile-save-failed') {
        // The Auth account exists even though Firestore denied the profile write.
        // Return to Login with an explicit warning, not a misleading generic failure.
        Navigator.of(context).pop<SignupReturn>(
          SignupReturn(
            email: email,
            profileSaved: false,
            message: 'Your login account was created, but its Firestore profile was rejected. Publish the users/{uid} security rule before using profile features. Details: ${e.message ?? e.code}',
          ),
        );
        return;
      }

      String message;
      switch (e.code) {
        case 'email-already-in-use':
          message = 'This email is already registered. Please log in.';
          break;
        case 'weak-password':
          message = 'Your password is too weak.';
          break;
        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;
        case 'network-request-failed':
          message = 'Network error. Please check your internet connection.';
          break;
        default:
          message = 'Signup error [${e.code}]: ${e.message ?? 'No additional details returned.'}';
      }
      _showMessage(message, isError: true);
    } on FirebaseException catch (e, stackTrace) {
      debugPrint('[MEDISCAN SIGNUP][FIREBASE ERROR] plugin=${e.plugin}; code=${e.code}; message=${e.message}\\n$stackTrace');
      if (!mounted) return;
      _showMessage('Firebase error [${e.code}]: ${e.message ?? 'No additional details returned.'}', isError: true);
    } catch (e, stackTrace) {
      debugPrint('[MEDISCAN SIGNUP][UNEXPECTED ERROR] type=${e.runtimeType}; error=$e\\n$stackTrace');
      if (!mounted) return;
      _showMessage('Unexpected signup error (${e.runtimeType}): $e', isError: true);
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  String? validateFullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your full name';
    }

    final name = value.trim();
    if (name.length < 3) return 'Name must be at least 3 characters';

    // Requires at least a first and last name. Allows common hyphenated names.
    final nameRegex = RegExp(r"^[a-zA-Z]+(?:[ '-][a-zA-Z]+)+$");
    if (!nameRegex.hasMatch(name)) return 'Enter your first and last name';

    return null;
  }

  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your email address';
    }

    final email = value.trim();
    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!emailRegex.hasMatch(email)) return 'Enter a valid email address';

    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Please enter a password';
    if (value.length < 8) return 'Password must be at least 8 characters';
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Include at least one uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Include at least one lowercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) return 'Include at least one number';
    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>_\-/\[\]+=;]').hasMatch(value)) {
      return 'Include at least one special character';
    }
    return null;
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? const Color(0xFFB3261E) : navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _socialSignIn({required bool useGoogle}) async {
    if (isLoading || socialLoadingProvider != null) return;

    if (!acceptedTerms) {
      _showMessage('Please agree to the Terms of Service and Privacy Policy.');
      return;
    }

    final providerName = useGoogle ? 'Google' : 'Apple';
    setState(() => socialLoadingProvider = providerName);

    try {
      debugPrint('[MEDISCAN SIGNUP] Starting $providerName account registration.');
      final authService = AuthService();
      final UserCredential? result = useGoogle
          ? await authService.signInWithGoogle()
          : await authService.signInWithApple();

      if (!mounted) return;
      if (result == null || result.user == null) {
        _showMessage('$providerName registration was cancelled.');
        return;
      }

      final email = result.user!.email ?? emailController.text.trim();
      debugPrint('[MEDISCAN SIGNUP] $providerName account and Firestore profile saved. uid=${result.user!.uid}');

      // Signup page creates/registers the provider account, then signs out.
      // The user returns to Login and chooses Continue with Google/Apple there.
      try {
        await FirebaseAuth.instance.signOut();
      } catch (e, stackTrace) {
        debugPrint('[MEDISCAN SIGNUP] Social sign-out warning: $e\\n$stackTrace');
      }

      if (!mounted) return;
      Navigator.of(context).pop<SignupReturn>(
        SignupReturn(
          email: email,
          profileSaved: true,
          message: '$providerName account created. Please continue from the Login screen using $providerName.',
        ),
      );
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('[MEDISCAN SIGNUP][$providerName AUTH ERROR] code=${e.code}; message=${e.message}\\n$stackTrace');
      if (!mounted) return;
      _showMessage('$providerName authentication error [${e.code}]: ${e.message ?? 'No details returned'}', isError: true);
    } on FirebaseException catch (e, stackTrace) {
      final email = FirebaseAuth.instance.currentUser?.email ?? emailController.text.trim();
      debugPrint('[MEDISCAN SIGNUP][$providerName FIRESTORE ERROR] plugin=${e.plugin}; code=${e.code}; message=${e.message}\\n$stackTrace');
      // OAuth may already have created the Auth user. Sign out and take the
      // user back to Login, while clearly marking that Firestore profile save failed.
      try {
        await FirebaseAuth.instance.signOut();
      } catch (signOutError) {
        debugPrint('[MEDISCAN SIGNUP] Sign-out after Firestore error failed: $signOutError');
      }
      if (!mounted) return;
      if (email.isNotEmpty) {
        Navigator.of(context).pop<SignupReturn>(
          SignupReturn(
            email: email,
            profileSaved: false,
            message: '$providerName account exists in Firebase Authentication, but Firestore denied its profile write (${e.code}). Publish the users/{uid} rule before continuing.',
          ),
        );
      } else {
        _showMessage('$providerName profile save failed [${e.code}]: ${e.message ?? 'No details'}', isError: true);
      }
    } catch (e, stackTrace) {
      debugPrint('[MEDISCAN SIGNUP][$providerName UNEXPECTED ERROR] type=${e.runtimeType}; error=$e\\n$stackTrace');
      if (!mounted) return;
      _showMessage('$providerName sign-in error (${e.runtimeType}): $e', isError: true);
    } finally {
      if (mounted) setState(() => socialLoadingProvider = null);
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF78879B), fontSize: 14),
      prefixIcon: Padding(
        padding: const EdgeInsets.fromLTRB(9, 8, 10, 8),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: blue, size: 21),
        ),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 62, minHeight: 54),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 17),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFDCE7F4), width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: blue, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFD64545)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFD64545), width: 1.5),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: navy,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _passwordRequirement(String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle_outline, color: teal, size: 16),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(color: Color(0xFF718096), fontSize: 11.5),
        ),
      ],
    );
  }

  Widget _socialButton({
    required Widget icon,
    required String label,
    required VoidCallback? onPressed,
    bool loading = false,
  }) {
    return Expanded(
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF17243A),
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFDDE5EF)),
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                const SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                icon,
              const SizedBox(width: 9),
              Text(
                loading ? 'Connecting...' : label,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth < 380 ? 16.0 : 22.0;

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(horizontalPadding, 10, horizontalPadding, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Material(
                            color: Colors.white,
                            shape: const CircleBorder(),
                            child: IconButton(
                              onPressed: () => Navigator.maybePop(context),
                              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                              color: navy,
                              tooltip: 'Back',
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _buildBrand(),
                        const SizedBox(height: 20),
                        _buildHero(constraints.maxWidth),
                        const SizedBox(height: 20),
                        _buildFormCard(),
                        const SizedBox(height: 22),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.verified_user_outlined, color: blue, size: 20),
                            SizedBox(width: 9),
                            Flexible(
                              child: Text(
                                'Your data is secure and encrypted',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Color(0xFF718096), fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBrand() {
    return Row(
      children: [
        Container(
          width: 55,
          height: 55,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFFD9E9FA)),
            boxShadow: const [BoxShadow(color: Color(0x142D78C7), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: const Icon(Icons.monitor_heart_rounded, color: blue, size: 34),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: const TextSpan(
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.7),
                children: [
                  TextSpan(text: 'MediScan', style: TextStyle(color: navy)),
                  TextSpan(text: 'AI', style: TextStyle(color: Color(0xFF18A8C4))),
                ],
              ),
            ),
            const SizedBox(height: 2),
            const Text('Intelligent Healthcare', style: TextStyle(color: Color(0xFF7D8CA1), fontSize: 12)),
          ],
        ),
      ],
    );
  }

  Widget _buildHero(double screenWidth) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 27, height: 1.14, fontWeight: FontWeight.w800, letterSpacing: -0.6),
                  children: const [
                    TextSpan(text: 'Create Your ', style: TextStyle(color: navy)),
                    TextSpan(text: 'Account', style: TextStyle(color: blue)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Join MediScan AI and take charge of your health.',
                style: TextStyle(color: Color(0xFF718096), fontSize: 14, height: 1.55),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 4,
          child: Align(
            alignment: Alignment.centerRight,
            child: _MedicalShieldIllustration(size: screenWidth < 380 ? 126 : 154),
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFFE6EEF8)),
        boxShadow: const [
          BoxShadow(color: Color(0x102A5D91), blurRadius: 22, offset: Offset(0, 8)),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _fieldLabel('Full Name'),
            TextFormField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: validateFullName,
              decoration: _inputDecoration(hint: 'Enter your full name', icon: Icons.person_outline_rounded),
            ),
            const SizedBox(height: 17),
            _fieldLabel('Email Address'),
            TextFormField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: validateEmail,
              decoration: _inputDecoration(hint: 'Enter your email address', icon: Icons.mail_outline_rounded),
            ),
            const SizedBox(height: 17),
            _fieldLabel('Password'),
            TextFormField(
              controller: passwordController,
              obscureText: obscurePassword,
              textInputAction: TextInputAction.next,
              validator: validatePassword,
              decoration: _inputDecoration(
                hint: 'Create a password',
                icon: Icons.lock_outline_rounded,
                suffix: IconButton(
                  onPressed: () => setState(() => obscurePassword = !obscurePassword),
                  icon: Icon(obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  color: const Color(0xFF738399),
                ),
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 13,
              runSpacing: 6,
              children: [
                const Text('Password must contain:', style: TextStyle(color: Color(0xFF718096), fontSize: 11.5)),
                _passwordRequirement('8+ characters'),
                _passwordRequirement('1 uppercase & lowercase'),
                _passwordRequirement('1 number'),
                _passwordRequirement('1 special character'),
              ],
            ),
            const SizedBox(height: 17),
            _fieldLabel('Confirm Password'),
            TextFormField(
              controller: confirmPasswordController,
              obscureText: obscureConfirmPassword,
              textInputAction: TextInputAction.done,
              validator: (value) {
                if (value == null || value.isEmpty) return 'Please confirm your password';
                if (value != passwordController.text) return 'Passwords do not match';
                return null;
              },
              decoration: _inputDecoration(
                hint: 'Confirm your password',
                icon: Icons.lock_outline_rounded,
                suffix: IconButton(
                  onPressed: () => setState(() => obscureConfirmPassword = !obscureConfirmPassword),
                  icon: Icon(obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  color: const Color(0xFF738399),
                ),
              ),
            ),
            const SizedBox(height: 15),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: acceptedTerms,
                    onChanged: (value) => setState(() => acceptedTerms = value ?? false),
                    activeColor: blue,
                    side: const BorderSide(color: Color(0xFF9BB4D0)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: RichText(
                    text: const TextSpan(
                      style: TextStyle(color: Color(0xFF718096), fontSize: 12.5, height: 1.4),
                      children: [
                        TextSpan(text: 'I agree to the '),
                        TextSpan(text: 'Terms of Service', style: TextStyle(color: blue, fontWeight: FontWeight.w600)),
                        TextSpan(text: ' and '),
                        TextSpan(text: 'Privacy Policy', style: TextStyle(color: blue, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 17),
            SizedBox(
              height: 55,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1264D9), Color(0xFF2698F2)]),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [BoxShadow(color: Color(0x30216DCE), blurRadius: 12, offset: Offset(0, 5))],
                ),
                child: ElevatedButton(
                  onPressed: (isLoading || socialLoadingProvider != null) ? null : signupUser,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    disabledBackgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: isLoading
                      ? const SizedBox(width: 23, height: 23, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4))
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 21),
                            SizedBox(width: 11),
                            Text('Create Account', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(child: Divider(color: Color(0xFFDDE6F0))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('or sign up with', style: TextStyle(color: Colors.blueGrey.shade400, fontSize: 13)),
                ),
                const Expanded(child: Divider(color: Color(0xFFDDE6F0))),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                _socialButton(
                  icon: const Text('G', style: TextStyle(color: Color(0xFF4285F4), fontSize: 22, fontWeight: FontWeight.w800)),
                  label: 'Continue with Google',
                  loading: socialLoadingProvider == 'Google',
                  onPressed: (isLoading || socialLoadingProvider != null)
                      ? null
                      : () => _socialSignIn(useGoogle: true),
                ),
                const SizedBox(width: 12),
                _socialButton(
                  icon: const _AppleMark(),
                  label: 'Continue with Apple',
                  loading: socialLoadingProvider == 'Apple',
                  onPressed: (isLoading || socialLoadingProvider != null)
                      ? null
                      : () => _socialSignIn(useGoogle: false),
                ),
              ],
            ),
            const SizedBox(height: 17),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Flexible(
                  child: Text('Already have an account? ', style: TextStyle(color: Color(0xFF718096), fontSize: 13)),
                ),
                TextButton(
                  onPressed: () => Navigator.maybePop(context),
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 3)),
                  child: const Text('Login', style: TextStyle(color: blue, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicalShieldIllustration extends StatelessWidget {
  const _MedicalShieldIllustration({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.18,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: size * 0.13,
            child: Container(
              width: size * 0.94,
              height: size * 0.16,
              decoration: BoxDecoration(
                color: const Color(0xFFD9ECFF),
                borderRadius: BorderRadius.circular(100),
                boxShadow: const [BoxShadow(color: Color(0x223C8AD8), blurRadius: 13, offset: Offset(0, 6))],
              ),
            ),
          ),
          Positioned(
            bottom: size * 0.18,
            child: Container(
              width: size * 0.84,
              height: size * 0.10,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFB9D9F8), width: 2),
                borderRadius: BorderRadius.circular(100),
              ),
            ),
          ),
          Transform.rotate(
            angle: -0.22,
            child: Container(
              width: size * 1.12,
              height: size * 0.36,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0x6689C6FA), width: 7),
                borderRadius: BorderRadius.circular(100),
              ),
            ),
          ),
          ClipPath(
            clipper: _ShieldClipper(),
            child: Container(
              width: size * 0.69,
              height: size * 0.82,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF8ED4FF), Color(0xFF2389EB), Color(0xFF0754C7)],
                ),
              ),
              child: const Center(
                child: Icon(Icons.add_rounded, color: Colors.white, size: 58),
              ),
            ),
          ),
          Positioned(
            top: size * 0.10,
            right: size * 0.02,
            child: _smallMedicalBadge(icon: Icons.description_outlined),
          ),
          Positioned(
            top: size * 0.20,
            left: size * 0.00,
            child: _smallMedicalBadge(icon: Icons.favorite_rounded),
          ),
        ],
      ),
    );
  }

  Widget _smallMedicalBadge({required IconData icon}) {
    return Container(
      width: 30,
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF5FF),
        border: Border.all(color: const Color(0xFFB6D9F8)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(icon, color: const Color(0xFF2389E8), size: 18),
    );
  }
}

class _ShieldClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width * 0.5, 0);
    path.quadraticBezierTo(size.width * 0.75, size.height * 0.13, size.width, size.height * 0.18);
    path.lineTo(size.width * 0.93, size.height * 0.58);
    path.quadraticBezierTo(size.width * 0.84, size.height * 0.84, size.width * 0.5, size.height);
    path.quadraticBezierTo(size.width * 0.16, size.height * 0.84, size.width * 0.07, size.height * 0.58);
    path.lineTo(0, size.height * 0.18);
    path.quadraticBezierTo(size.width * 0.25, size.height * 0.13, size.width * 0.5, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _AppleMark extends StatelessWidget {
  const _AppleMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 21,
      height: 23,
      child: CustomPaint(painter: _AppleMarkPainter()),
    );
  }
}

class _AppleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF101820);
    final body = Path()
      ..moveTo(size.width * 0.50, size.height * 0.30)
      ..cubicTo(size.width * 0.18, size.height * 0.10, size.width * 0.02, size.height * 0.40, size.width * 0.10, size.height * 0.66)
      ..cubicTo(size.width * 0.18, size.height * 0.98, size.width * 0.38, size.height, size.width * 0.50, size.height * 0.88)
      ..cubicTo(size.width * 0.66, size.height * 1.00, size.width * 0.85, size.height * 0.91, size.width * 0.93, size.height * 0.62)
      ..cubicTo(size.width * 1.02, size.height * 0.36, size.width * 0.80, size.height * 0.14, size.width * 0.50, size.height * 0.30)
      ..close();
    canvas.drawPath(body, paint);

    final leaf = Path()
      ..moveTo(size.width * 0.54, size.height * 0.20)
      ..quadraticBezierTo(size.width * 0.58, size.height * 0.01, size.width * 0.88, 0)
      ..quadraticBezierTo(size.width * 0.86, size.height * 0.18, size.width * 0.54, size.height * 0.20)
      ..close();
    canvas.drawPath(leaf, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
