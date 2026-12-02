import 'package:flutter/material.dart';
import 'package:twinslady_kedaton/core/widgets/empty_state.dart';

class SAReportsPage extends StatelessWidget {
  const SAReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: const EmptyState(
        icon: Icons.bar_chart_outlined,
        title: 'Belum ada laporan',
        subtitle: 'Laporan penjualan akan muncul di sini',
      ),
    );
  }
}
