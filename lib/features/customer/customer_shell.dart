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

class CustomerShell extends ConsumerStatefulWidget {
  const CustomerShell({super.key});

  @override
  ConsumerState<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends ConsumerState<CustomerShell> {
  final Set<int> _visitedTabs = {0};

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    switch (index) {
      case 0:
        return const CustomerHomePage();
      case 1:
        return const CustomerCategoriesPage();
      case 2:
        return const CustomerOrdersPage();
      case 3:
        return const CustomerNotificationsPage();
      case 4:
        return const CustomerProfilePage();
      default:
        return const SizedBox.shrink();
    }
  }

  void _onTabSelected(int index) {
    final prev = ref.read(customerTabProvider);
    setState(() {
      _visitedTabs.add(index);
    });
    ref.read(customerTabProvider.notifier).state = index;

    // Saat membuka tab Notifikasi, segarkan daftar & badge agar bebas dari error cache lama
    if (index == 3 && prev != 3) {
      ref.invalidate(userNotificationsProvider);
      ref.invalidate(unreadNotificationsCountProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(customerTabProvider);
    _visitedTabs.add(currentIndex);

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
          children: List.generate(5, _buildTab),
        ),
        bottomNavigationBar: FloatingDock(
          currentIndex: currentIndex,
          onSelected: _onTabSelected,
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
