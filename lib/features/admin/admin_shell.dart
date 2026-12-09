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

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  final Set<int> _visitedTabs = {0};

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    switch (index) {
      case 0:
        return const AdminDashboardPage();
      case 1:
        return const AdminProductsPage();
      case 2:
        return const AdminOrdersPage();
      case 3:
        return const AdminNotificationsPage();
      case 4:
        return const AdminProfilePage();
      default:
        return const SizedBox.shrink();
    }
  }

  void _onSelect(int index) {
    final prev = ref.read(adminTabProvider);
    setState(() => _visitedTabs.add(index));
    ref.read(adminTabProvider.notifier).state = index;
    if (index == 3 && prev != 3) {
      ref.invalidate(adminNotificationsProvider);
      ref.invalidate(adminUnreadCountProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(adminTabProvider);
    _visitedTabs.add(currentIndex);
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
        body: IndexedStack(
          index: currentIndex,
          children: List.generate(5, _buildTab),
        ),
        bottomNavigationBar: FloatingDock(
          currentIndex: currentIndex,
          onSelected: _onSelect,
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
