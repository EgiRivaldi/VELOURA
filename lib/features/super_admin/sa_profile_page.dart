import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/network/api_client.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';
import 'providers/sa_store_admins_provider.dart';

class SAProfilePage extends ConsumerWidget {
  const SAProfilePage({super.key});

  Future<void> _openStoreSettingsDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final current = await ref.read(storeSettingsProvider.future);
    if (!context.mounted) return;

    final nameCtrl = TextEditingController(text: current.storeName);
    final addrCtrl = TextEditingController(text: current.pickupAddress);
    final phoneCtrl = TextEditingController(text: current.contactPhone);
    final emailCtrl = TextEditingController(text: current.contactEmail);
    final hoursCtrl = TextEditingController(text: current.operatingHours);
    final instrCtrl = TextEditingController(text: current.pickupInstructions);
    final lowCtrl =
        TextEditingController(text: current.lowStockThreshold.toString());
    bool saving = false;
    String? errMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Pengaturan Toko (Click & Collect)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (errMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(errMsg!,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.error)),
                  ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Toko'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addrCtrl,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'Alamat Pengambilan'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Nomor Kontak Toko'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Email Kontak (Opsional)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hoursCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Jam Operasional'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: instrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Panduan Pengambilan Barang'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: lowCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Ambang Batas Stok Rendah'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      setModalState(() {
                        saving = true;
                        errMsg = null;
                      });
                      try {
                        await ref
                            .read(storeSettingsRepositoryProvider)
                            .updateSettings(
                              storeName: nameCtrl.text,
                              pickupAddress: addrCtrl.text,
                              contactPhone: phoneCtrl.text,
                              contactEmail: emailCtrl.text,
                              operatingHours: hoursCtrl.text,
                              pickupInstructions: instrCtrl.text,
                              lowStockThreshold:
                                  int.tryParse(lowCtrl.text.trim()) ?? 5,
                            );
                        ref.invalidate(storeSettingsProvider);
                        ref.invalidate(saAuditLogsProvider);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Pengaturan toko berhasil disimpan permanen.'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } on ApiException catch (e) {
                        setModalState(() {
                          saving = false;
                          errMsg = e.displayMessage;
                        });
                      }
                    },
              child: Text(saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAuditLogsSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (ctx, scrollCtrl) => Consumer(
          builder: (ctx, ref, _) {
            final logsAsync = ref.watch(saAuditLogsProvider);
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Log Audit Administratif',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: logsAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Gagal memuat: $e')),
                    data: (logs) {
                      if (logs.isEmpty) {
                        return const Center(
                          child: Text('Belum ada aktivitas administratif.'),
                        );
                      }
                      return ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(16),
                        itemCount: logs.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (_, i) {
                          final log = logs[i];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              log['summary']?.toString() ?? '-',
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${log['action']} • oleh ${log['actor_name']} • ${log['created_at'] ?? ''}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final storeAsync = ref.watch(storeSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil Super Admin')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.lightPink,
                    child: Icon(Icons.admin_panel_settings,
                        color: AppColors.primary, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Super Admin',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        if (user != null && user.email.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            style: const TextStyle(
                              color: AppColors.grey500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Super Admin',
                            style: TextStyle(
                              color: AppColors.accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading:
                      const Icon(Icons.store_outlined, color: AppColors.primary),
                  title: const Text('Pengaturan Toko (Click & Collect)'),
                  subtitle: Text(
                    storeAsync.valueOrNull?.isConfigured == true
                        ? storeAsync.valueOrNull!.pickupAddress
                        : 'Belum dikonfigurasi — tekan untuk mengisi alamat & jam toko',
                    style: const TextStyle(fontSize: 11),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openStoreSettingsDialog(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.history_edu_outlined,
                      color: AppColors.primary),
                  title: const Text('Log Audit Administratif'),
                  subtitle: const Text(
                    'Riwayat pengelolaan Admin, pengaturan toko, & ekspor laporan',
                    style: TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openAuditLogsSheet(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: AppColors.error),
              title: const Text('Keluar',
                  style: TextStyle(color: AppColors.error)),
              onTap: () async {
                await ref.read(authSessionControllerProvider).logout();
                if (context.mounted) context.go('/login');
              },
            ),
          ),
        ],
      ),
    );
  }
}
