
import 'package:flutter/material.dart';
import 'login.dart';

void main() {
  runApp(const MediScanApp());
}

// MediScan AI Brand Colors
class MediScanColors {
  static const navy = Color(0xFF102F50);
  static const blue = Color(0xFF1676C8);
  static const lightBlue = Color(0xFFEAF4FF);
  static const teal = Color(0xFF13A89E);
  static const background = Color(0xFFF8FBFF);
  static const grey = Color(0xFF778BA5);
}

class MediScanApp extends StatelessWidget {
  const MediScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MediScan AI',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: MediScanColors.background,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: MediScanColors.blue,
          primary: MediScanColors.blue,
        ),
      ),
      home: const WelcomeScreen(),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              Color(0xFFF5FAFF),
              Color(0xFFEAF5FF),
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 25),

                        // BRAND LOGO
                        _buildBrand(),

                        SizedBox(
                          height: screenHeight < 750 ? 20 : 35,
                        ),

                        // MEDICAL SCANNER ILLUSTRATION
                        const MedicalScannerIllustration(),

                        const SizedBox(height: 20),

                        // TAGLINE
                        const Text(
                          'Smarter Analysis.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            color: MediScanColors.navy,
                            letterSpacing: -0.6,
                          ),
                        ),

                        const SizedBox(height: 4),

                        const Text(
                          'Better Health.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            color: MediScanColors.teal,
                            letterSpacing: -0.6,
                          ),
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'Intelligent medical analysis powered by AI',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: MediScanColors.grey,
                            letterSpacing: 0.2,
                          ),
                        ),

                        const SizedBox(height: 30),

                        // GET STARTED BUTTON
                        SizedBox(
                          width: double.infinity,
                          height: 58,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF1676C8),
                                  Color(0xFF2798E8),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: MediScanColors.blue
                                      .withValues(alpha: 0.25),
                                  blurRadius: 18,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const LoginScreen(),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(18),
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Get Started',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 21,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 22),

                        // SECURITY FOOTER
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.verified_user_rounded,
                              color: MediScanColors.blue,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Intelligent Healthcare Experience',
                              style: TextStyle(
                                fontSize: 12,
                                color: MediScanColors.grey,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'Version 1.0.0  •  © 2026 MediScan AI',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF9AAABC),
                          ),
                        ),

                        const SizedBox(height: 15),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // BRAND SECTION
  Widget _buildBrand() {
    return Column(
      children: [
        Container(
          height: 105,
          width: 105,
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: const Color(0xFFD9EBFF),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: MediScanColors.blue.withValues(alpha: 0.12),
                blurRadius: 25,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Image.asset(
            'assets/images/logo.png',
            fit: BoxFit.contain,
          ),
        ),

        const SizedBox(height: 16),

        RichText(
          textAlign: TextAlign.center,
          text: const TextSpan(
            children: [
              TextSpan(
                text: 'MediScan',
                style: TextStyle(
                  fontSize: 35,
                  fontWeight: FontWeight.w800,
                  color: MediScanColors.navy,
                  letterSpacing: -1.2,
                ),
              ),
              TextSpan(
                text: 'AI',
                style: TextStyle(
                  fontSize: 35,
                  fontWeight: FontWeight.w800,
                  color: MediScanColors.teal,
                  letterSpacing: -1.2,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 5),

        const Text(
          'Intelligent Healthcare',
          style: TextStyle(
            fontSize: 15,
            color: MediScanColors.grey,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

// MEDICAL SCANNER ILLUSTRATION
class MedicalScannerIllustration extends StatelessWidget {
  const MedicalScannerIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 300,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // BACKGROUND GLOW
          Container(
            height: 245,
            width: 245,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFB9DEFF).withValues(alpha: 0.45),
                  Colors.white.withValues(alpha: 0.05),
                ],
              ),
            ),
          ),

          // OUTER SCANNER RING
          Container(
            height: 230,
            width: 230,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: MediScanColors.blue.withValues(alpha: 0.17),
                width: 2,
              ),
            ),
          ),

          // INNER SCANNER RING
          Container(
            height: 185,
            width: 185,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: MediScanColors.teal.withValues(alpha: 0.2),
                width: 1.5,
              ),
            ),
          ),

          // CENTRAL MEDICAL FIGURE
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 160,
                width: 120,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF68BFFF).withValues(alpha: 0.25),
                      const Color(0xFF1676C8).withValues(alpha: 0.12),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(65),
                ),
                child: const Icon(
                  Icons.accessibility_new_rounded,
                  size: 135,
                  color: Color(0xFF258BE0),
                ),
              ),

              const SizedBox(height: 5),

              Container(
                height: 15,
                width: 175,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(50),
                  boxShadow: [
                    BoxShadow(
                      color: MediScanColors.blue
                          .withValues(alpha: 0.3),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFBCE8FF),
                      Color(0xFF1676C8),
                      Color(0xFFBCE8FF),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // X-RAY CARD
          Positioned(
            left: 0,
            top: 85,
            child: _medicalCard(
              icon: Icons.monitor_heart_rounded,
              color: MediScanColors.blue,
            ),
          ),

          // BLOOD REPORT CARD
          Positioned(
            right: 0,
            top: 85,
            child: _medicalCard(
              icon: Icons.water_drop_rounded,
              color: MediScanColors.teal,
            ),
          ),

          // ECG CARD
          Positioned(
            left: 8,
            bottom: 25,
            child: _medicalCard(
              icon: Icons.show_chart_rounded,
              color: MediScanColors.teal,
            ),
          ),

          // SECURITY CARD
          Positioned(
            right: 8,
            bottom: 25,
            child: _medicalCard(
              icon: Icons.health_and_safety_rounded,
              color: MediScanColors.blue,
            ),
          ),

          // SMALL DECORATIVE DOTS
          Positioned(
            top: 30,
            left: 65,
            child: _dot(),
          ),

          Positioned(
            top: 20,
            right: 65,
            child: _dot(),
          ),

          Positioned(
            bottom: 15,
            left: 100,
            child: _dot(),
          ),

          Positioned(
            bottom: 15,
            right: 100,
            child: _dot(),
          ),
        ],
      ),
    );
  }

  Widget _medicalCard({
    required IconData icon,
    required Color color,
  }) {
    return Container(
      height: 65,
      width: 65,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFD8EAFF),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.12),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(
        icon,
        color: color,
        size: 34,
      ),
    );
  }

  Widget _dot() {
    return Container(
      height: 8,
      width: 8,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF80C7FF),
      ),
    );
  }
}
