import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../LoginScreen/LoginEnterEmailScreen.dart';
import 'SignUpUserDetail.dart';
class SignUpChooseOptionScreen extends StatefulWidget {
  const SignUpChooseOptionScreen({super.key});

  @override
  State<SignUpChooseOptionScreen> createState() => _SignUpChooseOptionScreenState();
}

class _SignUpChooseOptionScreenState extends State<SignUpChooseOptionScreen> {
  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      onBackPressed: () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text('Create New Account', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Choose how you want to sign up', style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(color: lightGreenBg, shape: BoxShape.circle),
            child: const Icon(Icons.add_home_work_outlined, size: 40, color: primaryGreen),
          ),
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 0,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignUpUserDetailsScreen())),
              icon: const Icon(Icons.mail_outline),
              label: const Padding(
                padding: EdgeInsets.only(left: 8.0),
                child: Text('Sign up with Email', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SocialButton(
            text: 'Sign up with Google',
            icon: Icons.g_mobiledata_rounded,
            iconColor: Colors.red,
            onPressed: () {},
          ),
          const SizedBox(height: 16),
          SocialButton(
            text: 'Sign up with Apple',
            icon: Icons.apple,
            iconColor: Colors.black,
            onPressed: () {},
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