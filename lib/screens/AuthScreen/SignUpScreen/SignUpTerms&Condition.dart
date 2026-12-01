import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';

import '../LoginScreen/LoginEnterEmailScreen.dart';
import 'SignupAccountCreated.dart';
class SignUpTermsConditionsScreen extends StatefulWidget {
  const SignUpTermsConditionsScreen({super.key});

  @override
  State<SignUpTermsConditionsScreen> createState() => _SignUpTermsConditionsScreenState();
}

class _SignUpTermsConditionsScreenState extends State<SignUpTermsConditionsScreen> {
  bool isChecked = true;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      onBackPressed: () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text('Terms & Conditions', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Please read and accept the terms to continue', style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(color: lightGreenBg, shape: BoxShape.circle),
            child: const Icon(Icons.assignment_outlined, size: 40, color: primaryGreen),
          ),
          const Spacer(),

          // Terms agreement row checkpoint
          Row(
            children: [
              Checkbox(
                value: isChecked,
                activeColor: primaryGreen,
                onChanged: (val) {
                  setState(() {
                    isChecked = val ?? false;
                  });
                },
              ),
              Expanded(
                child: RichText(
                  text: const TextSpan(
                    style: TextStyle(color: Colors.black87, fontSize: 13, height: 1.4),
                    children: [
                      TextSpan(text: 'I agree to the '),
                      TextSpan(text: 'Terms & Conditions ', style: TextStyle(color: primaryGreen, fontWeight: FontWeight.bold)),
                      TextSpan(text: 'and '),
                      TextSpan(text: 'Privacy Policy', style: TextStyle(color: primaryGreen, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              )
            ],
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            text: 'Create Account',
            onPressed: () => Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const SignUpSuccessScreen()),
                  (route) => false,
            ),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Already have an account? ', style: TextStyle(color: Colors.grey.shade600)),
              GestureDetector(
                onTap: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginEnterEmailScreen()),
                      (route) => false,
                ),
                child: const Text('Login', style: TextStyle(color: primaryGreen, fontWeight: FontWeight.bold)),
              ),
            ],
          )
        ],
      ),
    );
  }
}