import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twinslady_kedaton/core/widgets/floating_dock.dart';
import '../notifications/providers/notification_provider.dart';
import 'admin_dashboard_page.dart';
import 'admin_notifications_page.dart';
import 'admin_orders_page.dart';
import 'admin_products_page.dart';
import 'admin_profile_page.dart';

final adminTabProvider = StateProvider<int>((ref) => 0);

class AdminShell extends ConsumerWidget {
  const AdminShell({super.key});

  static const _pages = [
    AdminDashboardPage(),
    AdminProductsPage(),
    AdminOrdersPage(),
    AdminNotificationsPage(),
    AdminProfilePage(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(adminTabProvider);
    final unreadAsync = ref.watch(adminUnreadCountProvider);
    final unreadCount = unreadAsync.valueOrNull ?? 0;

    return PopScope(
      canPop: currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && currentIndex != 0) {
          ref.read(adminTabProvider.notifier).state = 0;
        }
      },
      child: Scaffold(
        body: IndexedStack(index: currentIndex, children: _pages),
        bottomNavigationBar: FloatingDock(
          currentIndex: currentIndex,
          onSelected: (i) => ref.read(adminTabProvider.notifier).state = i,
          items: [
            const DockItem(
              icon: Icons.dashboard_outlined,
              activeIcon: Icons.dashboard,
              label: 'Dashboard',
            ),
            const DockItem(
              icon: Icons.inventory_2_outlined,
              activeIcon: Icons.inventory_2,
              label: 'Produk',
            ),
            const DockItem(
              icon: Icons.receipt_long_outlined,
              activeIcon: Icons.receipt_long,
              label: 'Pesanan',
            ),
            DockItem(
              icon: Icons.notifications_outlined,
              activeIcon: Icons.notifications,
              label: 'Notifikasi',
              badgeCount: unreadCount,
            ),
            const DockItem(
              icon: Icons.person_outline,
              activeIcon: Icons.person,
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}
