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

  final _pages = const [
    SADashboardPage(),
    SAStoreAdminsPage(),
    SAPaymentsPage(),
    SAReportsPage(),
    SAProfilePage(),
  ];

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
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: FloatingDock(
        items: _items,
        currentIndex: _currentIndex,
        onSelected: (i) => setState(() => _currentIndex = i),
      ),
    );
  }
}
