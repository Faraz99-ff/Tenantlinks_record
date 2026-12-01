import 'package:flutter/material.dart';
import 'package:tenant_link/screens/BottomNavigationScreen/bottomnavigationbar.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
class LoginSuccessScreen extends StatelessWidget {
  const LoginSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      showAppBar: false,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(color: primaryGreen, shape: BoxShape.circle),
            child: const Icon(Icons.check, size: 60, color: Colors.white),
          ),
          const SizedBox(height: 32),
          const Text('Login Successful!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: primaryGreen)),
          const SizedBox(height: 12),
          Text(
            'Welcome back! You have been\nlogged in successfully.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, height: 1.4),
          ),
          const Spacer(),
          PrimaryButton(
            text: 'Go to Dashboard',
            onPressed: () {
           Navigator.push(context, MaterialPageRoute(builder: (context) => Bottomnavigationscreen(),));
            },
          ),
        ],
      ),
    );
  }
}