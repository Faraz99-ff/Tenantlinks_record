import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../SignUpScreen/SignUpChooseOption.dart';
import 'LoginEnterPasswordScreen.dart';

class LoginEnterEmailScreen extends StatefulWidget {
  const LoginEnterEmailScreen({super.key});

  @override
  State<LoginEnterEmailScreen> createState() => _LoginEnterEmailScreenState();
}

class _LoginEnterEmailScreenState extends State<LoginEnterEmailScreen> {
  final TextEditingController _emailController = TextEditingController();
  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      onBackPressed: () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Welcome Back!',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Login to continue to your account',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: lightGreenBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.email_outlined,
              size: 40,
              color: primaryGreen,
            ),
          ),
          const SizedBox(height: 32),
          CustomTextField(
            controller: _emailController,
            label: 'Email Address',
            hintText: 'Enter your email',
            prefixIcon: Icons.mail_outline,
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            text: 'Continue',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    LoginEnterPasswordScreen(email: _emailController.text),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey.shade300)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'or',
                  style: TextStyle(color: Colors.grey.shade500),
                ),
              ),
              Expanded(child: Divider(color: Colors.grey.shade300)),
            ],
          ),
          const SizedBox(height: 20),
          SocialButton(
            text: 'Login with Google',
            icon: Icons.g_mobiledata_rounded,
            iconColor: Colors.red,
            onPressed: () {},
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                "Don't have an account? ",
                style: TextStyle(color: Colors.grey.shade600),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SignUpChooseOptionScreen(),
                  ),
                ),
                child: const Text(
                  'Sign Up',
                  style: TextStyle(
                    color: primaryGreen,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
