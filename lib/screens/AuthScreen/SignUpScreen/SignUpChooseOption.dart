import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/app_ui.dart';
import '../LoginScreen/LoginEnterEmailScreen.dart';
import 'SignUpUserDetail.dart';

class SignUpChooseOptionScreen extends StatefulWidget {
  const SignUpChooseOptionScreen({super.key});

  @override
  State<SignUpChooseOptionScreen> createState() =>
      _SignUpChooseOptionScreenState();
}

class _SignUpChooseOptionScreenState extends State<SignUpChooseOptionScreen> {
  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      onBackPressed: () => Navigator.pop(context),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 8),
                  const AppLogo(size: 76),
                  const SizedBox(height: 18),
                  const Text(
                    'Create New Account',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Set up your TenantLink landlord workspace',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        PrimaryButton(
                          text: 'Continue with Email',
                          icon: Icons.mail_outline_rounded,
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SignUpUserDetailsScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Row(
                          children: [
                            Expanded(child: Divider(color: AppColors.border)),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'or',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Expanded(child: Divider(color: AppColors.border)),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SocialButton(
                          text: 'Sign up with Google',
                          icon: Icons.g_mobiledata_rounded,
                          iconColor: AppColors.danger,
                          onPressed: () {
                            AppSnackBar.showInfo(
                              context,
                              'Please continue with Email to create your account.',
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        SocialButton(
                          text: 'Sign up with Apple',
                          icon: Icons.apple_rounded,
                          iconColor: AppColors.textPrimary,
                          onPressed: () {
                            AppSnackBar.showInfo(
                              context,
                              'Please continue with Email to create your account.',
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 20),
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
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}