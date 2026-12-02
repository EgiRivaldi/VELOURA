import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/core/widgets/floating_dock.dart';
import '../notifications/providers/notification_provider.dart';
import 'customer_categories_page.dart';
import 'customer_home_page.dart';
import 'customer_notifications_page.dart';
import 'customer_orders_page.dart';
import 'customer_profile_page.dart';

final customerTabProvider = StateProvider<int>((ref) => 0);

class CustomerShell extends ConsumerWidget {
  const CustomerShell({super.key});

  static const _pages = [
    CustomerHomePage(),
    CustomerCategoriesPage(),
    CustomerOrdersPage(),
    CustomerNotificationsPage(),
    CustomerProfilePage(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(customerTabProvider);
    final unreadCountAsync = ref.watch(unreadNotificationsCountProvider);
    final unreadCount = unreadCountAsync.valueOrNull ?? 0;

    return PopScope(
      canPop: currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && currentIndex != 0) {
          ref.read(customerTabProvider.notifier).state = 0;
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: currentIndex,
          children: _pages,
        ),
        bottomNavigationBar: FloatingDock(
          currentIndex: currentIndex,
          onSelected: (i) => ref.read(customerTabProvider.notifier).state = i,
          items: [
            const DockItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home,
              label: 'Beranda',
            ),
            const DockItem(
              icon: Icons.category_outlined,
              activeIcon: Icons.category,
              label: 'Kategori',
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
              badgeColor: AppColors.accent,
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
