import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../SignUpScreen/SignUpChooseOption.dart';
import 'LoginEnterEmailScreen.dart';
class LoginWelcomeScreen extends StatelessWidget {
  const LoginWelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      showAppBar: false,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(),
          // Placeholder Graphic for House
          Container(
            padding: const EdgeInsets.all(28),
            decoration: const BoxDecoration(
              color: lightGreenBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.home_work_rounded,
              size: 84,
              color: primaryGreen,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'TenantLinks',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Manage your properties, tenants,\nrent, and maintenance in\none place.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.grey.shade600, height: 1.5),
          ),
          const Spacer(),
          PrimaryButton(
            text: 'Login',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginEnterEmailScreen())),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            text: 'Create New Account',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignUpChooseOptionScreen())),
          ),
          const SizedBox(height: 24),
          Text('Version 1.0.0', style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
        ],
      ),
    );
  }
}