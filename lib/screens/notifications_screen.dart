import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/app_notification.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filter = 'All'; // 'All', 'Unread', 'Rent'

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        title: const Text(
          'Notifications',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            icon: const Icon(Icons.done_all_rounded, color: Colors.white),
            onPressed: () async {
              await NotificationService.markAllAsRead();
              if (context.mounted) {
                AppSnackBar.showSuccess(
                  context,
                  'All notifications marked as read.',
                );
              }
            },
          ),
          IconButton(
            tooltip: 'Clear all notifications',
            icon: const Icon(Icons.delete_sweep_outlined, color: Colors.white),
            onPressed: () => _confirmClearAll(context),
          ),
        ],
      ),
      body: StreamBuilder<List<AppNotificationModel>>(
        stream: NotificationService.notificationsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppListSkeleton(itemCount: 5, hasAvatar: false);
          }
          if (snapshot.hasError) {
            return const EmptyStateView(
              icon: Icons.error_outline,
              title: 'Unable to load notifications',
              subtitle: 'Please try again in a moment.',
            );
          }

          final all = snapshot.data ?? [];
          final unreadCount = all.where((n) => !n.isRead).length;
          final rentCount = all.where((n) => n.type == 'rent').length;

          final filtered = all.where((n) {
            if (_filter == 'Unread') return !n.isRead;
            if (_filter == 'Rent') return n.type == 'rent';
            return true;
          }).toList();

          return Column(
            children: [
              // Filter Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    _filterChip('All (${all.length})', 'All'),
                    const SizedBox(width: 8),
                    _filterChip('Unread ($unreadCount)', 'Unread'),
                    const SizedBox(width: 8),
                    _filterChip('Rent ($rentCount)', 'Rent'),
                  ],
                ),
              ),

              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.notifications_none_rounded,
                        title: _filter == 'Unread'
                            ? 'No unread notifications'
                            : 'No notifications yet',
                        subtitle:
                            'Rent payments, new tenants, and maintenance updates will appear here.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          return _buildNotificationCard(item);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final selected = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(AppNotificationModel item) {
    IconData icon;
    Color iconColor;
    Color iconBg;

    if (item.type == 'maintenance') {
      icon = Icons.build_rounded;
      iconColor = AppColors.warning;
      iconBg = AppColors.warningBg;
    } else if (item.type == 'tenant') {
      icon = Icons.person_add_alt_1_rounded;
      iconColor = AppColors.info;
      iconBg = AppColors.infoBg;
    } else {
      icon = Icons.payments_rounded;
      iconColor = AppColors.success;
      iconBg = AppColors.successBg;
    }

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) async {
        await NotificationService.deleteNotification(item.id);
        if (mounted) {
          AppSnackBar.showInfo(context, 'Notification removed.');
        }
      },
      child: InkWell(
        onTap: () async {
          if (!item.isRead) {
            await NotificationService.markAsRead(item.id);
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: AppCard(
          color: item.isRead
              ? AppColors.surface
              : AppColors.primaryLight.withValues(alpha: 0.45),
          borderColor: item.isRead
              ? AppColors.border
              : AppColors.primary.withValues(alpha: 0.35),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (!item.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.message,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat('dd MMM yyyy, hh:mm a').format(item.createdAt),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Clear Notifications'),
        content: const Text(
          'Are you sure you want to delete all notifications?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await NotificationService.clearAll();
    if (context.mounted) {
      AppSnackBar.showInfo(context, 'All notifications cleared.');
    }
  }
}
