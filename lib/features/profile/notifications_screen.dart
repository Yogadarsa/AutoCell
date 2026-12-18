import 'package:flutter/material.dart';
import '../../core/market.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/models.dart';
import '../../core/providers/providers.dart';
import '../../core/widgets/widgets.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);

    final filtered = notifications.where((n) {
      if (_selectedFilter == 'All') return true;
      if (_selectedFilter == 'Bids') return n.type == NotificationType.bid;
      if (_selectedFilter == 'Auctions') {
        return n.type == NotificationType.auction;
      }
      if (_selectedFilter == 'Messages') {
        return n.type == NotificationType.message;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'Notifications',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref
                  .read(notificationsProvider.notifier)
                  .update(
                    (list) => [
                      for (final n in list)
                        AppNotification(
                          id: n.id,
                          title: n.title,
                          message: n.message,
                          timestamp: n.timestamp,
                          type: n.type,
                          isRead: true,
                        ),
                    ],
                  );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('All notifications marked as read'),
                ),
              );
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: ['All', 'Bids', 'Auctions', 'Messages'].map((f) {
                final isSel = _selectedFilter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChipWidget(
                    label: f,
                    isSelected: isSel,
                    onTap: () => setState(() => _selectedFilter = f),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          // Notifications List
          Expanded(
            child: filtered.isEmpty
                ? EmptyState(
                    icon: Icons.notifications_none,
                    title: 'No Notifications',
                    subtitle:
                        'You are all caught up with your vehicles and bids.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final n = filtered[idx];
                      return _buildNotificationCard(context, n);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(BuildContext context, AppNotification n) {
    IconData icon;
    Color iconColor;
    Color iconBg;

    switch (n.type) {
      case NotificationType.bid:
        icon = Icons.gavel;
        iconColor = AppColors.auction;
        iconBg = AppColors.auctionLight;
        break;
      case NotificationType.auction:
        icon = Icons.timer;
        iconColor = AppColors.live;
        iconBg = AppColors.errorLight;
        break;
      case NotificationType.message:
        icon = Icons.chat_bubble_outline;
        iconColor = AppColors.accent;
        iconBg = AppColors.accentLight;
        break;
      case NotificationType.favorite:
        icon = Icons.favorite_border;
        iconColor = AppColors.favorite;
        iconBg = AppColors.errorLight;
        break;
      case NotificationType.listing:
        icon = Icons.check_circle_outline;
        iconColor = AppColors.success;
        iconBg = AppColors.successLight;
        break;
      case NotificationType.general:
        icon = Icons.info_outline;
        iconColor = AppColors.primary;
        iconBg = AppColors.backgroundLight;
        break;
    }

    return Dismissible(
      key: Key(n.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) {
        ref
            .read(notificationsProvider.notifier)
            .update((list) => list.where((item) => item.id != n.id).toList());
      },
      child: Container(
        decoration: BoxDecoration(
          color: n.isRead ? Colors.white : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: n.isRead
                ? AppColors.border
                : AppColors.accent.withValues(alpha: 0.5),
            width: n.isRead ? 1 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            // Mark as read
            ref
                .read(notificationsProvider.notifier)
                .update(
                  (list) => [
                    for (final item in list)
                      if (item.id == n.id)
                        AppNotification(
                          id: item.id,
                          title: item.title,
                          message: item.message,
                          timestamp: item.timestamp,
                          type: item.type,
                          isRead: true,
                        )
                      else
                        item,
                  ],
                );

            if (n.type == NotificationType.message) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const Messages()),
              );
            } else if (n.type == NotificationType.bid ||
                n.type == NotificationType.auction) {
              context.push('/my-bids');
            } else if (n.type == NotificationType.listing) {
              context.push('/my-listings');
            } else if (n.type == NotificationType.favorite) {
              context.go('/favorites');
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            n.title,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: n.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            _formatTimestamp(n.timestamp),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        n.message,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!n.isRead) ...[
                  const SizedBox(width: 8),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else {
      return '${diff.inDays}d ago';
    }
  }
}
