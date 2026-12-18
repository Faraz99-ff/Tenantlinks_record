import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;
import 'package:tenant_link/screens/AuthScreen/LoginScreen/Loginwelcomescreen.dart';
import 'package:tenant_link/screens/BottomNavigationScreen/bottomnavigationbar.dart';
import 'package:tenant_link/theme/app_theme.dart';
import 'package:tenant_link/widgets/app_ui.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const MyApp());

  // Initialize auxiliary local/remote clients after first frame so native splash clears quickly.
  unawaited(Hive.initFlutter().then((_) => Hive.openBox("houses")));
  unawaited(
    Supabase.initialize(
      url: 'https://nnthmwkfdecmtixermjo.supabase.co',
      anonKey: 'sb_publishable_nI47vU2oCLdld5kZx4K9XA_mawF7FDs',
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TenantLink',
      theme: AppTheme.lightTheme,
      home: AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Branded splash loader while Firebase auth initializes
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppLogo(size: 112),
                  SizedBox(height: 20),
                  AppSkeletonBox(width: 150, height: 10),
                  SizedBox(height: 8),
                  AppSkeletonBox(width: 96, height: 8),
                ],
              ),
            ),
          );
        }

        // User is logged in → go to Dashboard
        if (snapshot.hasData && snapshot.data != null) {
          return const Bottomnavigationscreen();
        }

        // User is NOT logged in → go to Login
        return const LoginWelcomeScreen();
      },
    );
  }
}
