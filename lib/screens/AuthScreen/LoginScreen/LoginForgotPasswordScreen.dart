import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../../../widgets/app_ui.dart';

class LoginForgotPasswordScreen extends StatefulWidget {
  const LoginForgotPasswordScreen({super.key});

  @override
  State<LoginForgotPasswordScreen> createState() =>
      _LoginForgotPasswordScreenState();
}

class _LoginForgotPasswordScreenState extends State<LoginForgotPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      onBackPressed: () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Forgot Password?',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              "No worries! Enter your email and we'll send you reset instructions.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, height: 1.4),
            ),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: lightGreenBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.mark_email_unread_outlined,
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
            text: 'Send Reset Link',
            onPressed: () async {
              final email = _emailController.text.trim();
              if (email.isEmpty) {
                AppSnackBar.showError(
                  context,
                  'Please enter your email address.',
                );
                return;
              }
              try {
                await FirebaseAuth.instance.sendPasswordResetEmail(
                  email: email,
                );
                if (!context.mounted) return;
                AppSnackBar.showSuccess(
                  context,
                  'Password reset email sent to $email.',
                );
              } on FirebaseAuthException catch (e) {
                if (!context.mounted) return;
                AppSnackBar.showError(
                  context,
                  e.message ?? 'Could not send password reset email.',
                );
              }
            },
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Text(
              'Back to Login',
              style: TextStyle(
                color: primaryGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
