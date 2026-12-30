import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mediscan_ai/Screens/login.dart';

import 'package:mediscan_ai/Screens/xray_upload.dart';
import 'package:mediscan_ai/Screens/ecg_upload.dart';
import 'bloodreport_upload.dart';
import 'medical_history.dart';

// MediScan AI healthcare theme (kept consistent with Login / Signup screens).
const Color kBackgroundColor = Color(0xFFF4F9FE);
const Color kNavy = Color(0xFF102F50);
const Color kBlue = Color(0xFF1676C8);
const Color kTeal = Color(0xFF13A89E);
const Color kTextSecondary = Color(0xFF71839B);
const Color kBorder = Color(0xFFDCEBFA);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  String userName = 'Patient';
  bool isLoading = true;
  bool _logoutInProgress = false;

  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  Stream<QuerySnapshot<Map<String, dynamic>>>? _medicalResultsStream;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );

    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      // The app's medical_results rules use patientId to scope each user's records.
      _medicalResultsStream = FirebaseFirestore.instance
          .collection('medical_results')
          .where('patientId', isEqualTo: user.uid)
          .snapshots();
    }

    getUserData();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> getUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      if (userDoc.exists) {
        final data = userDoc.data();
        final savedName = data?['name']?.toString().trim();
        if (savedName != null && savedName.isNotEmpty) {
          userName = savedName;
        }
      }
    } catch (e) {
      debugPrint('getUserData error: $e');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
        _controller.forward();
      }
    }
  }

  Future<void> logout() async {
    if (_logoutInProgress) {
      debugPrint('[LOGOUT][GUARD] Logout already in progress; duplicate tap ignored.');
      return;
    }

    debugPrint('[LOGOUT][START] Logout button pressed.');
    debugPrint('[LOGOUT][AUTH] Current user: '
        '${FirebaseAuth.instance.currentUser?.uid ?? "null"}');

    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Confirm Logout',
          style: TextStyle(color: kNavy, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to log out of MediScan AI?',
          style: TextStyle(color: kTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout != true) {
      debugPrint('[LOGOUT][CANCELLED] User cancelled logout.');
      return;
    }

    if (!mounted) {
      debugPrint('[LOGOUT][ABORT] Dashboard disposed before logout started.');
      return;
    }

    setState(() => _logoutInProgress = true);

    String stage = 'Starting Firebase sign-out';
    try {
      debugPrint('[LOGOUT][STEP 1] Calling FirebaseAuth.signOut().');
      stage = 'FirebaseAuth.signOut()';

      await FirebaseAuth.instance.signOut().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw TimeoutException(
            'Firebase sign-out did not finish within 15 seconds.',
          );
        },
      );

      final userAfterSignOut = FirebaseAuth.instance.currentUser;
      debugPrint('[LOGOUT][STEP 2] signOut() completed. '
          'Current user after sign-out: ${userAfterSignOut?.uid ?? "null"}');

      if (userAfterSignOut != null) {
        throw StateError(
          'Firebase signOut() completed, but currentUser is still not null.',
        );
      }

      if (!mounted) {
        debugPrint('[LOGOUT][ABORT] Dashboard disposed after Firebase sign-out.');
        return;
      }

      stage = 'Opening LoginScreen using the root Navigator';
      debugPrint('[LOGOUT][STEP 3] Navigating to LoginScreen. '
          'Navigator: rootNavigator=true');

      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/login-after-logout'),
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );

      debugPrint('[LOGOUT][SUCCESS] Firebase signed out and LoginScreen '
          'navigation command was issued.');
    } catch (error, stackTrace) {
      debugPrint('[LOGOUT][FAILED] Stage: $stage');
      debugPrint('[LOGOUT][FAILED] Error type: ${error.runtimeType}');
      debugPrint('[LOGOUT][FAILED] Error: $error');
      debugPrint('[LOGOUT][STACK TRACE]\\n$stackTrace');

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Logout diagnostic'),
          content: SingleChildScrollView(
            child: SelectableText(
              'Logout failed at:\\n$stage\\n\\n'
              'Error type:\\n${error.runtimeType}\\n\\n'
              'Details:\\n$error\\n\\n'
              'Check the Debug Console for the full stack trace.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _logoutInProgress = false);
      }
      debugPrint('[LOGOUT][END] Logout handler finished.');
    }
  }

  void _openPage(Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: kBackgroundColor,
        body: Center(
          child: CircularProgressIndicator(
            color: kBlue,
            strokeWidth: 2.5,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: kBackgroundColor,
      drawer: _settingsDrawer(),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _topBar(),
                  const SizedBox(height: 18),
                  _welcomeHero(),
                  const SizedBox(height: 22),
                  _sectionTitle(
                    'Quick Stats',
                    subtitle: 'Your medical analysis overview',
                  ),
                  const SizedBox(height: 12),
                  _quickStatsCard(),
                  const SizedBox(height: 24),
                  _sectionTitle(
                    'Explore Modules',
                    subtitle: 'Choose a service to get started',
                  ),
                  const SizedBox(height: 14),
                  _moduleGrid(),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'MediScan AI  •  Intelligent Healthcare',
                      style: TextStyle(
                        color: kTextSecondary.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }


  Widget _settingsDrawer() {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? 'Email not available';

    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF145AA8), Color(0xFF39A8E8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 58,
                    width: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(Icons.health_and_safety_rounded,
                        color: Colors.white, size: 35),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'MediScan AI',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _drawerItem(
              icon: Icons.person_outline_rounded,
              title: 'Edit Details',
              subtitle: 'Update your profile information',
              onTap: () {
                Navigator.pop(context);
                _showEditDetailsDialog();
              },
            ),
            _drawerItem(
              icon: Icons.shield_outlined,
              title: 'Privacy & Security',
              subtitle: 'Your account and data privacy',
              onTap: () {
                Navigator.pop(context);
                _showInfoDialog(
                  title: 'Privacy & Security',
                  icon: Icons.shield_outlined,
                  message:
                      'Your account is protected through Firebase Authentication. '
                      'Your medical records are associated with your signed-in account. '
                      'Keep your login credentials private and always sign out on shared devices.',
                );
              },
            ),
            _drawerItem(
              icon: Icons.info_outline_rounded,
              title: 'About MediScan AI',
              subtitle: 'Learn about this application',
              onTap: () {
                Navigator.pop(context);
                _showInfoDialog(
                  title: 'About MediScan AI',
                  icon: Icons.health_and_safety_rounded,
                  message:
                      'MediScan AI is an AI-powered healthcare support application '
                      'designed to help users explore medical analyses such as X-ray, '
                      'ECG and blood reports, and review their medical history. '
                      'Its results are informational and should not replace advice '
                      'or diagnosis from a qualified healthcare professional.',
                );
              },
            ),
            const Spacer(),
            const Divider(color: kBorder, height: 1),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                'MediScan AI  •  Intelligent Healthcare',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: kTextSecondary.withValues(alpha: 0.9),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 5),
      leading: Container(
        height: 43,
        width: 43,
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4FF),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: kBlue, size: 23),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: kNavy,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: kTextSecondary, fontSize: 11),
      ),
      trailing: const Icon(Icons.chevron_right_rounded,
          color: kTextSecondary),
      onTap: onTap,
    );
  }

  Future<void> _showEditDetailsDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final nameController = TextEditingController(text: userName);
    bool saving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Edit Details',
            style: TextStyle(color: kNavy, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Full Name',
                    style: TextStyle(
                      color: kNavy,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: 'Enter your full name',
                      prefixIcon: const Icon(Icons.person_outline, color: kBlue),
                      filled: true,
                      fillColor: kBackgroundColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: kBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: kBorder),
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'Email Address',
                    style: TextStyle(
                      color: kNavy,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: kBorder),
                    ),
                    child: Text(
                      user.email ?? 'Not available',
                      style: const TextStyle(color: kTextSecondary),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Email is shown for reference and cannot be changed here.',
                    style: TextStyle(color: kTextSecondary, fontSize: 10.5),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: saving
                  ? null
                  : () async {
                      final newName = nameController.text.trim();
                      if (newName.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please enter your name.')),
                        );
                        return;
                      }

                      setDialogState(() => saving = true);
                      try {
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(user.uid)
                            .set({'name': newName}, SetOptions(merge: true));

                        await user.updateDisplayName(newName);

                        if (!mounted) return;
                        setState(() => userName = newName);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          const SnackBar(
                            content: Text('Profile details updated successfully.'),
                            backgroundColor: kTeal,
                          ),
                        );
                      } catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text('Could not update profile: $error'),
                            ),
                          );
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      height: 17,
                      width: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
  }

  Future<void> _showInfoDialog({
    required String title,
    required IconData icon,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: Row(
          children: [
            Icon(icon, color: kBlue),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: kNavy,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: kTextSecondary,
            height: 1.55,
            fontSize: 13,
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        Container(
          height: 48,
          width: 48,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: kBorder),
            boxShadow: [
              BoxShadow(
                color: kBlue.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Image.asset(
            'assets/images/logo.png',
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(
              Icons.medical_services_rounded,
              color: kBlue,
              size: 29,
            ),
          ),
        ),
        const SizedBox(width: 11),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'MediScan ',
                      style: TextStyle(
                        color: kNavy,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    TextSpan(
                      text: 'AI',
                      style: TextStyle(
                        color: kTeal,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 1),
              Text(
                'AI-Powered Medical Analysis',
                style: TextStyle(
                  color: kTextSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        Builder(
          builder: (drawerContext) => Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: 'Settings',
              onPressed: () => Scaffold.of(drawerContext).openDrawer(),
              icon: const Icon(
                Icons.menu_rounded,
                color: kBlue,
                size: 23,
              ),
            ),
          ),
        ),
        const SizedBox(width: 7),
        Material(
          color: Colors.white,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: 'Log out',
            onPressed: _logoutInProgress ? null : logout,
            icon: _logoutInProgress
                ? const SizedBox(
                    height: 19,
                    width: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: kBlue,
                    ),
                  )
                : const Icon(
                    Icons.logout_rounded,
                    color: kBlue,
                    size: 21,
                  ),
          ),
        ),
      ],
    );
  }

  Widget _welcomeHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 15, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF145AA8),
            Color(0xFF1676C8),
            Color(0xFF39A8E8),
          ],
        ),
        borderRadius: BorderRadius.circular(27),
        boxShadow: [
          BoxShadow(
            color: kBlue.withValues(alpha: 0.20),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -32,
            top: -42,
            child: Container(
              height: 175,
              width: 175,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: -58,
            child: Container(
              height: 145,
              width: 145,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.13),
                  width: 18,
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, $userName 👋',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Welcome to MediScan AI',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      height: 4,
                      width: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF8DE7E0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 13),
                    const Text(
                      'AI-Powered Medical Analysis',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Analyze X-rays, ECG and blood reports with intelligent tools.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: 11.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 165,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 128,
                        width: 118,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.health_and_safety_rounded,
                        color: Colors.white,
                        size: 105,
                        shadows: [
                          Shadow(
                            color: Color(0x55305C9D),
                            blurRadius: 18,
                            offset: Offset(0, 7),
                          ),
                        ],
                      ),
                      Positioned(
                        right: 0,
                        top: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: kNavy.withValues(alpha: 0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Text(
                            'AI',
                            style: TextStyle(
                              color: kBlue,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 2,
                        bottom: 5,
                        child: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8DE7E0),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.monitor_heart_rounded,
                            color: kNavy,
                            size: 23,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: kNavy,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              color: kTextSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _quickStatsCard() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _medicalResultsStream,
      builder: (context, snapshot) {
        String total = '—';
        String normal = '—';
        String abnormal = '—';

        if (snapshot.hasData) {
          final documents = snapshot.data!.docs;
          total = documents.length.toString();

          var normalCount = 0;
          var abnormalCount = 0;
          var classifiedCount = 0;

          for (final document in documents) {
            final outcome = _extractOutcome(document.data());
            if (outcome == 'normal') {
              normalCount++;
              classifiedCount++;
            } else if (outcome == 'abnormal') {
              abnormalCount++;
              classifiedCount++;
            }
          }

          if (documents.isEmpty || classifiedCount > 0) {
            normal = normalCount.toString();
            abnormal = abnormalCount.toString();
          }
        }

        if (snapshot.hasError) {
          debugPrint('Medical stats stream error: ${snapshot.error}');
          total = '—';
          normal = '—';
          abnormal = '—';
        }

        return Container(
          padding: const EdgeInsets.fromLTRB(16, 17, 16, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: kBorder),
            boxShadow: [
              BoxShadow(
                color: kBlue.withValues(alpha: 0.07),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Analysis Overview',
                      style: TextStyle(
                        color: kNavy,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF4FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'All time',
                      style: TextStyle(
                        color: kBlue,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _statItem(
                      icon: Icons.layers_rounded,
                      color: kBlue,
                      value: total,
                      label: 'Total Scans',
                    ),
                  ),
                  _statDivider(),
                  Expanded(
                    child: _statItem(
                      icon: Icons.check_circle_outline_rounded,
                      color: const Color(0xFF159B70),
                      value: normal,
                      label: 'Normal',
                    ),
                  ),
                  _statDivider(),
                  Expanded(
                    child: _statItem(
                      icon: Icons.warning_amber_rounded,
                      color: const Color(0xFFE45D62),
                      value: abnormal,
                      label: 'Abnormal',
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _statItem({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 25),
        const SizedBox(height: 7),
        Text(
          value,
          style: const TextStyle(
            color: kNavy,
            fontSize: 25,
            fontWeight: FontWeight.w900,
            height: 1,
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: const TextStyle(
              color: kTextSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statDivider() {
    return Container(
      height: 67,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      color: kBorder,
    );
  }

  Widget _moduleGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 12) / 2;
        final cardHeight = cardWidth * 1.02;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: _moduleCard(
                title: 'X-ray Analysis',
                subtitle: 'AI chest X-ray screening',
                icon: Icons.biotech_rounded,
                color: const Color(0xFF1676C8),
                background: const Color(0xFFE7F3FF),
                onTap: () => _openPage(const XrayUploadScreen()),
              ),
            ),
            SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: _moduleCard(
                title: 'ECG Analysis',
                subtitle: 'Heart rhythm analysis',
                icon: Icons.monitor_heart_rounded,
                color: const Color(0xFFE65B68),
                background: const Color(0xFFFFEFF2),
                onTap: () => _openPage(const ECGUploadScreen()),
              ),
            ),
            SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: _moduleCard(
                title: 'Blood Report',
                subtitle: 'Understand lab results',
                icon: Icons.bloodtype_rounded,
                color: const Color(0xFF159B83),
                background: const Color(0xFFE8F8F5),
                onTap: () => _openPage(const BloodReportUploadScreen()),
              ),
            ),
            SizedBox(
              width: cardWidth,
              height: cardHeight,
              child: _moduleCard(
                title: 'Medical History',
                subtitle: 'Your previous analyses',
                icon: Icons.medical_information_rounded,
                color: const Color(0xFF8663D8),
                background: const Color(0xFFF2EDFF),
                onTap: () => _openPage(const MedicalHistoryScreen()),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _moduleCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color background,
    required VoidCallback onTap,
  }) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.08),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -24,
                bottom: -36,
                child: Container(
                  height: 100,
                  width: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.38),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        height: 53,
                        width: 53,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.10),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: color, size: 29),
                      ),
                      const Spacer(),
                      Container(
                        height: 30,
                        width: 30,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.90),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: color,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kNavy,
                      fontSize: 15,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kTextSecondary,
                      fontSize: 10.5,
                      height: 1.25,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Returns a normalized class for common result field names. If a document
  // has no recognizable outcome, the Normal / Abnormal stats remain as '—'
  // rather than displaying misleading zeroes.
  String? _extractOutcome(Map<String, dynamic> data) {
    if (data['isNormal'] is bool) {
      return data['isNormal'] == true ? 'normal' : 'abnormal';
    }

    if (data['isAbnormal'] is bool) {
      return data['isAbnormal'] == true ? 'abnormal' : 'normal';
    }

    const outcomeKeys = <String>{
      'result',
      'prediction',
      'predictedclass',
      'diagnosis',
      'classification',
      'label',
      'outcome',
      'interpretation',
      'finding',
      'status',
      'class',
      'predictionresult',
      'resulttext',
    };

    String? normalizeOutcome(String raw) {
      final outcome = raw.toLowerCase().trim();
      if (outcome.isEmpty) return null;

      if (outcome.contains('no abnormality') ||
          outcome.contains('no disease') ||
          outcome.contains('negative')) {
        return 'normal';
      }

      if (outcome.contains('abnormal') ||
          outcome.contains('pneumonia') ||
          outcome.contains('fracture') ||
          outcome.contains('tuberculosis') ||
          outcome.contains('positive') ||
          outcome.contains('disease') ||
          outcome.contains('infarction') ||
          outcome.contains('myocardial') ||
          outcome.contains('not normal')) {
        return 'abnormal';
      }

      if (outcome == 'normal' ||
          outcome.contains('normal')) {
        return 'normal';
      }
      return null;
    }

    String? search(Object? value) {
      if (value is String) return normalizeOutcome(value);

      if (value is Map) {
        // Check recognized result fields first, but continue if a field only
        // contains a workflow value such as "completed" rather than a finding.
        for (final entry in value.entries) {
          final key = entry.key.toString().toLowerCase().replaceAll('_', '');
          if (outcomeKeys.contains(key)) {
            final found = search(entry.value);
            if (found != null) return found;
          }
        }

        // Results can also be nested inside an object returned by an API.
        for (final nested in value.values) {
          if (nested is Map || nested is List) {
            final found = search(nested);
            if (found != null) return found;
          }
        }
      }

      if (value is List) {
        for (final item in value) {
          final found = search(item);
          if (found != null) return found;
        }
      }
      return null;
    }

    return search(data);
  }
}
