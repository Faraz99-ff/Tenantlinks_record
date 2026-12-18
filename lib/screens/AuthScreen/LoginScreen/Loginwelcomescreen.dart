import 'package:flutter/material.dart';

import '../../../Customwidget/Customappbar,scaffold.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/app_ui.dart';
import '../SignUpScreen/SignUpChooseOption.dart';
import 'LoginEnterEmailScreen.dart';

class LoginWelcomeScreen extends StatelessWidget {
  const LoginWelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // Top Deep Navy-Blue Hero Header with Official Logo
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 56, 24, 34),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primaryDark, AppColors.primary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  const AppFadeSlideIn(delayMs: 0, child: AppLogo(size: 112)),
                  const SizedBox(height: 18),
                  AppFadeSlideIn(
                    delayMs: 80,
                    child: RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                        children: [
                          TextSpan(
                            text: 'TENANT ',
                            style: TextStyle(color: Colors.white),
                          ),
                          TextSpan(
                            text: 'LINK',
                            style: TextStyle(color: Color(0xFFBFD9EE)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  AppFadeSlideIn(
                    delayMs: 140,
                    child: Text(
                      'Connecting Landlords & Tenants',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                children: [
                  AppFadeSlideIn(
                    delayMs: 180,
                    child: AppCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          const Text(
                            'Smart Property & Rent Control',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Track properties, monthly rent, maintenance expenses, PDF receipts, and media folders cleanly in one place.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              _FeaturePill(
                                icon: Icons.apartment_rounded,
                                label: 'Properties',
                              ),
                              _FeaturePill(
                                icon: Icons.receipt_long_rounded,
                                label: 'PDF Receipts',
                              ),
                              _FeaturePill(
                                icon: Icons.folder_copy_rounded,
                                label: 'Media Vault',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppFadeSlideIn(
                    delayMs: 240,
                    child: PrimaryButton(
                      text: 'Sign In',
                      icon: Icons.login_rounded,
                      onPressed: () => Navigator.push(
                        context,
                        AppPageRoute(
                          builder: (_) => const LoginEnterEmailScreen(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppFadeSlideIn(
                    delayMs: 290,
                    child: SecondaryButton(
                      text: 'Create New Account',
                      icon: Icons.person_add_alt_1_rounded,
                      onPressed: () => Navigator.push(
                        context,
                        AppPageRoute(
                          builder: (_) => const SignUpChooseOptionScreen(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'TenantLink • Version 1.0.0',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeaturePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
}