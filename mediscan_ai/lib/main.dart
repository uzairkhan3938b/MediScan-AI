
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:mediscan_ai/Screens/splash_screen.dart';
import 'package:mediscan_ai/Screens/login.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint("Firebase initialization failed: $e");
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MediScan AI',

      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),

      // Register Login route
      routes: {
        '/login': (context) => const LoginScreen(),
      },

      // Start with Splash Screen
      home: const MediScanApp(),
    );
  }
}
