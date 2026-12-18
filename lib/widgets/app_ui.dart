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
    } else if (normalized == 'cut from maintenance' ||
        normalized == 'maint cut' ||
        normalized == 'maintenance cut') {
      fg = const Color(0xFF0F766E);
      bg = const Color(0xFFCCFBF1);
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
          return AppSkeletonBox(
            width: width,
            height: height ?? 140,
            borderRadius: borderRadius ?? BorderRadius.circular(10),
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

/// Animated shimmer skeleton placeholder box/circle used across loading states.
class AppSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final bool isCircle;
  final Color? baseColor;
  final Color? highlightColor;

  const AppSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius,
    this.isCircle = false,
    this.baseColor,
    this.highlightColor,
  });

  @override
  State<AppSkeletonBox> createState() => _AppSkeletonBoxState();
}

class _AppSkeletonBoxState extends State<AppSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.baseColor ?? const Color(0xFFE3EAF3);
    final highlight = widget.highlightColor ?? const Color(0xFFF3F6FB);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = _controller.value * 2.4 - 1.2;
        return Container(
          width: widget.isCircle ? widget.height : widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.isCircle
                ? null
                : (widget.borderRadius ?? BorderRadius.circular(10)),
            gradient: LinearGradient(
              begin: Alignment(slide - 0.7, -0.2),
              end: Alignment(slide + 0.7, 0.2),
              colors: [base, highlight, base],
            ),
          ),
        );
      },
    );
  }
}

/// Sleek shimmer skeleton bar for inline action buttons & overlays.
class AppInlineSkeletonPulse extends StatelessWidget {
  final double width;
  final double height;
  final Color? baseColor;
  final Color? highlightColor;

  const AppInlineSkeletonPulse({
    super.key,
    this.width = 64,
    this.height = 12,
    this.baseColor,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    return AppSkeletonBox(
      width: width,
      height: height,
      borderRadius: BorderRadius.circular(height),
      baseColor: baseColor ?? Colors.white.withValues(alpha: 0.35),
      highlightColor: highlightColor ?? Colors.white.withValues(alpha: 0.75),
    );
  }
}

/// Skeleton list mimicking Tenant, Property, Payment, Work, or Notification cards.
class AppListSkeleton extends StatelessWidget {
  final int itemCount;
  final bool hasAvatar;
  final bool shrinkWrap;
  final EdgeInsetsGeometry padding;

  const AppListSkeleton({
    super.key,
    this.itemCount = 5,
    this.hasAvatar = true,
    this.shrinkWrap = false,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 20),
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: padding,
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            if (hasAvatar) ...[
              const AppSkeletonBox(height: 46, isCircle: true),
              const SizedBox(width: 12),
            ],
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSkeletonBox(width: 145, height: 14),
                  SizedBox(height: 8),
                  AppSkeletonBox(width: 210, height: 11),
                  SizedBox(height: 8),
                  AppSkeletonBox(width: 90, height: 10),
                ],
              ),
            ),
            const SizedBox(width: 10),
            AppSkeletonBox(
              width: 58,
              height: 22,
              borderRadius: BorderRadius.circular(20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two-column shimmer skeleton grid for Media Gallery & folder cards.
class AppGridSkeleton extends StatelessWidget {
  final int itemCount;
  final double childAspectRatio;

  const AppGridSkeleton({
    super.key,
    this.itemCount = 6,
    this.childAspectRatio = 0.82,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: itemCount,
      itemBuilder: (_, __) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppSkeletonBox(
                width: double.infinity,
                height: 120,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(15),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSkeletonBox(width: 96, height: 12),
                  SizedBox(height: 6),
                  AppSkeletonBox(width: 68, height: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dashboard shimmer skeleton mimicking Header, KPI cards, Summary card & List.
class AppDashboardSkeleton extends StatelessWidget {
  const AppDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              AppSkeletonBox(height: 46, width: 46),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSkeletonBox(width: 95, height: 12),
                    SizedBox(height: 6),
                    AppSkeletonBox(width: 150, height: 20),
                  ],
                ),
              ),
              AppSkeletonBox(height: 36, isCircle: true),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: List.generate(
              3,
              (i) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 2 ? 10 : 0),
                  child: AppSkeletonBox(
                    height: 98,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(
              3,
              (i) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 2 ? 10 : 0),
                  child: AppSkeletonBox(
                    height: 98,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          AppSkeletonBox(
            width: double.infinity,
            height: 168,
            borderRadius: BorderRadius.circular(20),
          ),
          const SizedBox(height: 16),
          const AppListSkeleton(
            itemCount: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}

/// Smooth fade + gentle upward slide entrance animation for cards and list rows.
class AppFadeSlideIn extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final Duration duration;
  final double offsetY;

  const AppFadeSlideIn({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.duration = const Duration(milliseconds: 360),
    this.offsetY = 14,
  });

  @override
  State<AppFadeSlideIn> createState() => _AppFadeSlideInState();
}

class _AppFadeSlideInState extends State<AppFadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 100),
      end: Offset.zero,
    ).animate(curved);

    if (widget.delayMs <= 0) {
      _controller.forward();
    } else {
      Future.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Smooth tactile scale-on-press wrapper for interactive cards and tiles.
class AppScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  const AppScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
  });

  @override
  State<AppScaleTap> createState() => _AppScaleTapState();
}

class _AppScaleTapState extends State<AppScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.975 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: InkWell(
        onTap: widget.onTap,
        onTapDown: widget.onTap != null
            ? (_) => setState(() => _pressed = true)
            : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        borderRadius: widget.borderRadius ?? BorderRadius.circular(16),
        child: widget.child,
      ),
    );
  }
}

/// Smooth slide + fade page route used across screen transitions.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder})
    : super(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      );
}

/// Runs an async task (e.g. fetching receipt images & building PDF) while showing
/// a sleek non-blocking shimmer loading dialog, closing cleanly before return.
Future<T?> runWithLoadingDialog<T>(
  BuildContext context, {
  required Future<T> Function() task,
  String title = 'Preparing Official Receipt...',
  String subtitle = 'Loading details & generating PDF document',
}) async {
  if (!context.mounted) return await task();

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(size: 54, compact: true),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              const AppSkeletonBox(width: 180, height: 10),
              const SizedBox(height: 6),
              const AppSkeletonBox(width: 120, height: 8),
            ],
          ),
        ),
      ),
    ),
  );

  try {
    return await task();
  } catch (e) {
    if (context.mounted) {
      AppSnackBar.showError(context, 'Unable to prepare PDF: $e');
    }
    return null;
  } finally {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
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
