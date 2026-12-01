import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../../BottomNavigationScreen/bottomnavigationbar.dart';
class SignUpSuccessScreen extends StatelessWidget {
  const SignUpSuccessScreen({super.key});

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
          const Text('Account Created!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: primaryGreen)),
          const SizedBox(height: 12),
          Text(
            'Your account has been created\nsuccessfully.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, height: 1.4),
          ),
          const Spacer(),
          PrimaryButton(
            text: 'Go to Dashboard',
            onPressed: () {
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => Bottomnavigationscreen(),));
            },
          ),
        ],
      ),
    );
  }
}