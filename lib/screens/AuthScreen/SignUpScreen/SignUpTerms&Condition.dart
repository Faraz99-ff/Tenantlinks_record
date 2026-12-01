import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/app_ui.dart';
import '../LoginScreen/LoginEnterEmailScreen.dart';
import 'SignupAccountCreated.dart';

class SignUpTermsConditionsScreen extends StatefulWidget {
  const SignUpTermsConditionsScreen({super.key});

  @override
  State<SignUpTermsConditionsScreen> createState() =>
      _SignUpTermsConditionsScreenState();
}

class _SignUpTermsConditionsScreenState
    extends State<SignUpTermsConditionsScreen> {
  bool isChecked = true;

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
                  const SizedBox(height: 6),
                  const AppLogo(size: 68),
                  const SizedBox(height: 16),
                  const Text(
                    'Terms & Conditions',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Please review and accept our workspace terms',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 20),

                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _termRow(
                          Icons.shield_outlined,
                          'Secure Record Storage',
                          'Property, tenant, and receipt data is stored privately under your authenticated account.',
                        ),
                        const Divider(height: 20),
                        _termRow(
                          Icons.receipt_long_outlined,
                          'Receipts & Media',
                          'Uploaded photos and PDF receipts remain editable or removable at any time.',
                        ),
                        const Divider(height: 20),
                        Row(
                          children: [
                            Checkbox(
                              value: isChecked,
                              activeColor: AppColors.primary,
                              onChanged: (val) =>
                                  setState(() => isChecked = val ?? false),
                            ),
                            Expanded(
                              child: RichText(
                                text: const TextSpan(
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                  children: [
                                    TextSpan(text: 'I agree to the '),
                                    TextSpan(
                                      text: 'Terms & Conditions',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    TextSpan(text: ' and '),
                                    TextSpan(
                                      text: 'Privacy Policy',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        PrimaryButton(
                          text: 'Finish Setup',
                          icon: Icons.check_circle_outline_rounded,
                          onPressed: () {
                            if (!isChecked) {
                              AppSnackBar.showError(
                                context,
                                'Please accept the Terms & Conditions to continue.',
                              );
                              return;
                            }
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SignUpSuccessScreen(),
                              ),
                              (route) => false,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 18),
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

  Widget _termRow(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}