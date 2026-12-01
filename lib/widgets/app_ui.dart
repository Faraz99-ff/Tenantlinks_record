import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Branded TenantLink logo card using the official app icon asset (`assets/icon/icon.png`).
class AppLogo extends StatelessWidget {
  final double size;
  final bool compact;
  final bool showBorder;

  const AppLogo({
    super.key,
    this.size = 96,
    this.compact = false,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = compact ? size * 0.28 : size * 0.22;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(compact ? size * 0.08 : size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: showBorder
            ? Border.all(
                color: AppColors.primary.withValues(alpha: 0.14),
                width: compact ? 1 : 1.5,
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: compact ? 0.08 : 0.14),
            blurRadius: compact ? 10 : 22,
            offset: Offset(0, compact ? 4 : 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius * 0.8),
        child: Image.asset(
          'assets/icon/icon.png',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Container(
            color: AppColors.primaryLight,
            alignment: Alignment.center,
            child: Icon(
              Icons.apartment_rounded,
              size: size * 0.52,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact inline brand pill showing the TenantLink logo and title for screen headers.
class AppBrandBadge extends StatelessWidget {
  final String subtitle;
  final bool lightOnDark;

  const AppBrandBadge({
    super.key,
    this.subtitle = 'TENANT LINK',
    this.lightOnDark = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: lightOnDark
            ? Colors.white.withValues(alpha: 0.16)
            : AppColors.primaryLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: lightOnDark
              ? Colors.white.withValues(alpha: 0.24)
              : AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppLogo(size: 20, compact: true, showBorder: false),
          const SizedBox(width: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: lightOnDark ? Colors.white : AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Consistent rounded surface card with subtle border and whisper shadow.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Consistent semantic status pill used across Dashboard, Tenants, and Reports.
class StatusBadge extends StatelessWidget {
  final String status;
  final bool compact;

  const StatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = status.trim().toLowerCase();
    Color fg;
    Color bg;

    if (normalized == 'paid') {
      fg = AppColors.success;
      bg = AppColors.successBg;
    } else if (normalized == 'partial') {
      fg = AppColors.info;
      bg = AppColors.infoBg;
    } else if (normalized == 'leave') {
      fg = AppColors.neutral;
      bg = AppColors.neutralBg;
    } else if (normalized == 'unpaid') {
      fg = AppColors.danger;
      bg = AppColors.dangerBg;
    } else {
      fg = AppColors.warning;
      bg = AppColors.warningBg;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.isEmpty ? 'Pending' : status,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: compact ? 10.5 : 11.5,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Normalizes an optional media URL stored in Firestore.
/// Returns `null` for null, empty, `"null"`, or invalid URLs, and upgrades
/// `http://res.cloudinary.com` URLs to `https://`.
String? normalizeMediaUrl(dynamic raw) {
  if (raw == null) return null;
  final trimmed = raw.toString().trim();
  if (trimmed.isEmpty || trimmed.toLowerCase() == 'null') return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  if (scheme == 'http' && uri.host.toLowerCase() == 'res.cloudinary.com') {
    return uri.replace(scheme: 'https').toString();
  }
  return trimmed;
}

/// Network avatar with crisp initials fallback and graceful error handling.
class AppAvatar extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const AppAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.radius = 22,
    this.backgroundColor,
    this.foregroundColor,
  });

  Widget _buildInitials() {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? AppColors.primaryLight,
      child: Text(
        initial,
        style: TextStyle(
          color: foregroundColor ?? AppColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.72,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanUrl = normalizeMediaUrl(imageUrl);
    if (cleanUrl == null) {
      return _buildInitials();
    }

    final size = radius * 2;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: Image.network(
          cleanUrl,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return _buildInitials();
          },
          errorBuilder: (_, __, ___) => _buildInitials(),
        ),
      ),
    );
  }
}

/// Resilient network image widget with loading indicator, PDF handling, and 404 fallback.
class AppNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final String missingLabel;
  final String errorLabel;
  final VoidCallback? onSetNull;
  final VoidCallback? onReplace;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.missingLabel = 'No Media (null)',
    this.errorLabel = 'Picture unavailable (404)',
    this.onSetNull,
    this.onReplace,
  });

  Widget _wrap({required Widget child}) {
    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: child);
    }
    return child;
  }

  Widget _buildFallback({
    required IconData icon,
    required String label,
    required Color tint,
    required Color bgColor,
    bool showClearAction = false,
  }) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: borderRadius ?? BorderRadius.circular(10),
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: tint, size: 28),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tint,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (showClearAction && (onSetNull != null || onReplace != null)) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onReplace != null)
                      OutlinedButton.icon(
                        onPressed: onReplace,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.upload_rounded, size: 14),
                        label: const Text('Upload', style: TextStyle(fontSize: 11)),
                      ),
                    if (onSetNull != null)
                      OutlinedButton.icon(
                        onPressed: onSetNull,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.block_rounded, size: 14),
                        label: const Text('Set null', style: TextStyle(fontSize: 11)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanUrl = normalizeMediaUrl(imageUrl);
    if (cleanUrl == null) {
      return _buildFallback(
        icon: Icons.hide_image_outlined,
        label: missingLabel,
        tint: AppColors.textSecondary,
        bgColor: AppColors.neutralBg,
        showClearAction: onReplace != null,
      );
    }

    if (cleanUrl.toLowerCase().contains('.pdf')) {
      return _buildFallback(
        icon: Icons.picture_as_pdf_rounded,
        label: 'PDF Document\n$cleanUrl',
        tint: AppColors.danger,
        bgColor: AppColors.dangerBg,
        showClearAction: true,
      );
    }

    return _wrap(
      child: Image.network(
        cleanUrl,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: width,
            height: height,
            color: AppColors.neutralBg,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (_, __, ___) => _buildFallback(
          icon: Icons.broken_image_outlined,
          label: errorLabel,
          tint: AppColors.warning,
          bgColor: AppColors.warningBg,
          showClearAction: true,
        ),
      ),
    );
  }
}

/// Consistent section header with optional trailing action widget.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Clean empty state placeholder.
class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: AppColors.primary),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Consistent English floating SnackBar helper across the entire app.
class AppSnackBar {
  static void showSuccess(BuildContext context, String message) {
    _show(
      context,
      message: message,
      icon: Icons.check_circle_rounded,
      backgroundColor: AppColors.primaryDark,
    );
  }

  static void showError(BuildContext context, String message) {
    _show(
      context,
      message: message,
      icon: Icons.error_outline_rounded,
      backgroundColor: AppColors.danger,
    );
  }

  static void showInfo(BuildContext context, String message) {
    _show(
      context,
      message: message,
      icon: Icons.info_outline_rounded,
      backgroundColor: AppColors.textPrimary,
    );
  }

  static void _show(
    BuildContext context, {
    required String message,
    required IconData icon,
    required Color backgroundColor,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: backgroundColor,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
