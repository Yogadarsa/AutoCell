import 'package:flutter/material.dart';
import '../../core/market.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/providers/providers.dart';
import '../../core/providers/auth_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(authStateProvider);
    final auth = ref.watch(authServiceProvider);
    final myAuctionIds = ref.watch(myAuctionIdsProvider).valueOrNull;
    final auctionStates = ref.watch(auctionStatesProvider).valueOrNull;
    final bidCount = myAuctionIds?.length ?? 0;
    final wonCount =
        auctionStates?.values
            .where(
              (auction) =>
                  auction.status == 'closed' &&
                  auction.winnerId != null &&
                  auction.winnerId == auth.userId,
            )
            .length ??
        0;
    final listingCount = ref
        .watch(vehiclesProvider)
        .where((vehicle) => vehicle.isUserListing)
        .length;
    final favoritesCount = ref.watch(favoritesProvider).length;
    final notifications = ref.watch(notificationsProvider);
    final unreadNotifications = notifications.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'My Profile',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // User Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          auth.displayName.substring(0, 1).toUpperCase(),
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    auth.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.person_outline,
                                  color: AppColors.accent,
                                  size: 18,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              auth.email ??
                                  (auth.isDemo
                                      ? 'Local demo account'
                                      : 'Sign in to place bids'),
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.successLight,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.gavel,
                                        size: 12,
                                        color: AppColors.warning,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        auth.isDemo
                                            ? 'Demo'
                                            : auth.userId == null
                                            ? 'Guest'
                                            : 'Bidder',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.success,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  auth.isDemo
                                      ? 'Bids stay on this device'
                                      : auth.userId == null
                                      ? 'Sign in to bid'
                                      : 'Auto Cell account',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 28, color: AppColors.border),

                  // Stats Grid
                  Row(
                    children: [
                      _buildStatColumn(
                        context,
                        '$listingCount',
                        'Listings',
                        () => context.push('/my-listings'),
                      ),
                      _buildDivider(),
                      _buildStatColumn(
                        context,
                        myAuctionIds == null ? '—' : '$bidCount',
                        'Bids',
                        () => context.push('/my-bids'),
                      ),
                      _buildDivider(),
                      _buildStatColumn(
                        context,
                        auctionStates == null ? '—' : '$wonCount',
                        'Won',
                        () => context.push('/won-auctions'),
                      ),
                      _buildDivider(),
                      _buildStatColumn(
                        context,
                        '$favoritesCount',
                        'Saved',
                        () => context.go('/favorites'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            ListTile(
              leading: const Icon(Icons.forum_outlined),
              title: const Text('Messages & pickup'),
              subtitle: const Text(
                'Discuss offers, test drives and collection',
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const Messages()),
              ),
            ),
            // Navigation Sections
            _buildSectionContainer([
              _buildProfileTile(
                icon: Icons.directions_car_outlined,
                iconColor: AppColors.primary,
                title: 'My Listings',
                subtitle: 'Manage your active and sold vehicles',
                badgeText: '$listingCount active',
                onTap: () => context.push('/my-listings'),
              ),
              _buildProfileTile(
                icon: Icons.gavel_outlined,
                iconColor: AppColors.auction,
                title: 'My Bids',
                subtitle: 'Track active auctions and your bids',
                badgeText: bidCount > 0 ? '$bidCount auctions' : null,
                badgeColor: AppColors.auctionLight,
                badgeTextColor: AppColors.auction,
                onTap: () => context.push('/my-bids'),
              ),
              _buildProfileTile(
                icon: Icons.emoji_events_outlined,
                iconColor: AppColors.accent,
                title: 'Won Auctions',
                subtitle: 'Vehicles won through competitive bidding',
                badgeText: wonCount > 0 ? '$wonCount won' : null,
                badgeColor: AppColors.successLight,
                badgeTextColor: AppColors.success,
                onTap: () => context.push('/won-auctions'),
              ),
            ]),

            const SizedBox(height: 16),

            _buildSectionContainer([
              _buildProfileTile(
                icon: Icons.notifications_none_outlined,
                iconColor: AppColors.warning,
                title: 'Notifications',
                subtitle: 'Auction alerts, messages and bids',
                badgeText: unreadNotifications > 0
                    ? '$unreadNotifications new'
                    : null,
                badgeColor: AppColors.live,
                badgeTextColor: Colors.white,
                onTap: () => context.push('/notifications'),
              ),
              _buildProfileTile(
                icon: Icons.compare_arrows_outlined,
                iconColor: AppColors.accent,
                title: 'Vehicle Comparison',
                subtitle: 'Compare vehicles side by side',
                onTap: () => context.push('/compare'),
              ),
              _buildProfileTile(
                icon: Icons.settings_outlined,
                iconColor: AppColors.textPrimary,
                title: 'Account Settings',
                subtitle: 'Preferences, security, notifications',
                onTap: () => context.push('/settings'),
              ),
            ]),

            const SizedBox(height: 16),

            _buildSectionContainer([
              _buildProfileTile(
                icon: Icons.help_outline,
                iconColor: AppColors.primary,
                title: 'Buying and selling',
                subtitle: 'Payment, pickup and viewing arrangements',
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Buying and selling'),
                    content: const Text(
                      'Use Messages to agree on a viewing, payment and pickup. Auto Cell does not collect money. Inspect the vehicle and its documents before paying. Mark a fixed-price listing sold once the exchange is complete.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
              ),
              _buildProfileTile(
                icon: Icons.logout,
                iconColor: AppColors.error,
                title: auth.userId == null ? 'Sign In' : 'Log Out',
                subtitle: auth.userId == null
                    ? 'Sign in to place bids'
                    : 'Sign out of this session',
                isDestructive: true,
                onTap: () => auth.userId == null
                    ? context.push('/login')
                    : _confirmLogout(context, ref),
              ),
            ]),

            const SizedBox(height: 30),
            Text(
              'Auto Cell v1.0.0 (Build 2026.1)',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(
    BuildContext context,
    String value,
    String label,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Container(height: 30, width: 1, color: AppColors.border);
  }

  Widget _buildSectionContainer(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildProfileTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    String? badgeText,
    Color? badgeColor,
    Color? badgeTextColor,
    bool isDestructive = false,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: isDestructive ? AppColors.error : AppColors.primary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badgeText != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor ?? AppColors.backgroundLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badgeText,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: badgeTextColor ?? AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          const Icon(
            Icons.chevron_right,
            size: 20,
            color: AppColors.textTertiary,
          ),
        ],
      ),
      onTap: onTap,
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Log Out',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Are you sure you want to log out of your Auto Cell account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ref.read(authServiceProvider).signOut();
                if (context.mounted) context.go('/login');
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not sign out. Please try again.'),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }
}
