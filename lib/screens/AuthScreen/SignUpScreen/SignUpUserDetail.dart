import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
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

  final bool _isLoading = false;

  @override
  void dispose() {
    _fullnameController.dispose();
    _emailaddressController.dispose();
    _phonenumberController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      onBackPressed: () => Navigator.pop(context),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'Create Account',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter your details to create account',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),

            // 1. User Info Fields
            CustomTextField(
              controller: _fullnameController,
              label: 'Full Name',
              hintText: 'Enter your full name',
              prefixIcon: Icons.person_outline,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _emailaddressController,
              label: 'Email Address',
              hintText: 'Enter your email',
              prefixIcon: Icons.mail_outline,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _phonenumberController,
              label: 'Phone Number',
              hintText: 'Enter your phone number',
              prefixIcon: Icons.phone_outlined,
            ),
            const SizedBox(height: 16),

            // 2. Inline Password Fields
            CustomTextField(
              controller: _passwordController,
              label: 'Password',
              hintText: 'Enter password',
              prefixIcon: Icons.lock_outline,
              isPassword: true,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _confirmPasswordController,
              label: 'Confirm Password',
              hintText: 'Confirm password',
              prefixIcon: Icons.lock_outline,
              isPassword: true,
            ),
            const SizedBox(height: 32),

            // 3. Form Submission Action
            PrimaryButton(
              text: 'Continue',
              onPressed: () async {
                // Front-end validations
                if (_fullnameController.text.trim().isEmpty ||
                    _emailaddressController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Name and Email are required.'),
                    ),
                  );
                  return;
                }

                if (_passwordController.text !=
                    _confirmPasswordController.text) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Passwords do not match!')),
                  );
                  return;
                }

                if (_passwordController.text.length < 6) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Password must be at least 6 characters.'),
                    ),
                  );
                  return;
                }

                // setState(() => _isLoading = true);

                try {
                  // Direct Inline Firebase User Creation Call
                  UserCredential userCredential = await FirebaseAuth.instance
                      .createUserWithEmailAndPassword(
                        email: _emailaddressController.text.trim(),
                        password: _passwordController.text,
                      );

                  // Immediately attach the user's Full Name profile metadata
                  if (userCredential.user != null) {
                    await userCredential.user!.updateDisplayName(
                      _fullnameController.text.trim(),
                    );
                  }

                  if (mounted) {
                    // Moving on to your legal checks/finalization step
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SignUpTermsConditionsScreen(),
                      ),
                    );
                  }
                } on FirebaseAuthException catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(e.message ?? 'An auth error occurred.'),
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: ${e.toString()}')),
                    );
                  }
                }
                // } finally {
                //   if (mounted) setState(() => _isLoading = false);
                // }
              },
            ),
            const SizedBox(height: 40),

            // 4. Footnote Redirect Switch
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Already have an account? ',
                  style: TextStyle(color: Colors.grey.shade600),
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
                    'Login',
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
      ),
    );
  }
}
