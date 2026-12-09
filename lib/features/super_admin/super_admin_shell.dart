import 'package:flutter/material.dart';
import 'package:twinslady_kedaton/core/widgets/floating_dock.dart';
import 'sa_dashboard_page.dart';
import 'sa_store_admins_page.dart';
import 'sa_payments_page.dart';
import 'sa_reports_page.dart';
import 'sa_profile_page.dart';

class SuperAdminShell extends StatefulWidget {
  const SuperAdminShell({super.key});

  @override
  State<SuperAdminShell> createState() => _SuperAdminShellState();
}

class _SuperAdminShellState extends State<SuperAdminShell> {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    switch (index) {
      case 0:
        return const SADashboardPage();
      case 1:
        return const SAStoreAdminsPage();
      case 2:
        return const SAPaymentsPage();
      case 3:
        return const SAReportsPage();
      case 4:
        return const SAProfilePage();
      default:
        return const SizedBox.shrink();
    }
  }

  static const _items = [
    DockItem(
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
      label: 'Dashboard',
    ),
    DockItem(
      icon: Icons.people_outline,
      activeIcon: Icons.people,
      label: 'Admin',
    ),
    DockItem(
      icon: Icons.payments_outlined,
      activeIcon: Icons.payments,
      label: 'Bayar',
    ),
    DockItem(
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart,
      label: 'Laporan',
    ),
    DockItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: List.generate(5, _buildTab),
      ),
      bottomNavigationBar: FloatingDock(
        items: _items,
        currentIndex: _currentIndex,
        onSelected: (i) => setState(() {
          _visitedTabs.add(i);
          _currentIndex = i;
        }),
      ),
    );
  }
}
