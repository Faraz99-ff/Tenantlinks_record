import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/app_ui.dart';
import '../LoginScreen/LoginEnterEmailScreen.dart';
import 'SignUpTerms&Condition.dart';

class SignUpUserDetailsScreen extends StatefulWidget {
  const SignUpUserDetailsScreen({super.key});

  @override
  State<SignUpUserDetailsScreen> createState() =>
      _SignUpUserDetailsScreenState();
}

class _SignUpUserDetailsScreenState extends State<SignUpUserDetailsScreen> {
  final TextEditingController _fullnameController = TextEditingController();
  final TextEditingController _emailaddressController = TextEditingController();
  final TextEditingController _phonenumberController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _fullnameController.dispose();
    _emailaddressController.dispose();
    _phonenumberController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitSignUp() async {
    final fullName = _fullnameController.text.trim();
    final email = _emailaddressController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    if (fullName.isEmpty || email.isEmpty) {
      AppSnackBar.showError(context, 'Full Name and Email are required.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      AppSnackBar.showError(context, 'Please enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      AppSnackBar.showError(
        context,
        'Password must be at least 6 characters.',
      );
      return;
    }
    if (password != confirm) {
      AppSnackBar.showError(context, 'Passwords do not match.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);

      if (userCredential.user != null) {
        await userCredential.user!.updateDisplayName(fullName);
      }

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const SignUpTermsConditionsScreen(),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.message ?? 'Could not create your account.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Error: ${e.toString()}');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      onBackPressed: () => Navigator.pop(context),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const AppLogo(size: 64),
            const SizedBox(height: 14),
            const Text(
              'Create Account',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter your details to get started',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 20),

            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  CustomTextField(
                    controller: _fullnameController,
                    label: 'Full Name',
                    hintText: 'Enter your full name',
                    prefixIcon: Icons.person_outline_rounded,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _emailaddressController,
                    label: 'Email Address',
                    hintText: 'you@example.com',
                    prefixIcon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _phonenumberController,
                    label: 'Phone Number',
                    hintText: '03XX-XXXXXXX',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _passwordController,
                    label: 'Password',
                    hintText: 'Minimum 6 characters',
                    prefixIcon: Icons.lock_outline_rounded,
                    isPassword: true,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _confirmPasswordController,
                    label: 'Confirm Password',
                    hintText: 'Re-enter your password',
                    prefixIcon: Icons.lock_outline_rounded,
                    isPassword: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitSignUp(),
                  ),
                  const SizedBox(height: 22),
                  PrimaryButton(
                    text: 'Continue',
                    icon: Icons.arrow_forward_rounded,
                    isLoading: _isLoading,
                    onPressed: _submitSignUp,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Already have an account? ',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                GestureDetector(
                  onTap: () => Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LoginEnterEmailScreen(),
                    ),
                    (route) => false,
                  ),
                  child: const Text(
                    'Sign In',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
