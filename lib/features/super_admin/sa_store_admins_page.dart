import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/repositories/api_store_admin_repository.dart';
import 'providers/sa_store_admins_provider.dart';

class SAStoreAdminsPage extends ConsumerStatefulWidget {
  const SAStoreAdminsPage({super.key});

  @override
  ConsumerState<SAStoreAdminsPage> createState() => _SAStoreAdminsPageState();
}

class _SAStoreAdminsPageState extends ConsumerState<SAStoreAdminsPage> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showCreateAdminDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.person_add_alt_1, color: AppColors.primary),
              SizedBox(width: 10),
              Text(
                'Tambah Admin Toko',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (errorMsg != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        errorMsg!,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.error),
                      ),
                    ),
                  ],
                  AppTextField(
                    controller: nameCtrl,
                    labelText: 'Nama Lengkap Admin',
                    hintText: 'Contoh: Rina Staf Toko',
                    prefixIcon: Icons.badge_outlined,
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Nama minimal 2 karakter'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: emailCtrl,
                    labelText: 'Email Login Admin',
                    hintText: 'staf@veloura.id',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Masukkan email yang valid'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: phoneCtrl,
                    labelText: 'No. HP (Opsional)',
                    hintText: '08xxxxxxxxxx',
                    prefixIcon: Icons.phone_outlined,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: passCtrl,
                    labelText: 'Password Sementara (min 8, huruf & angka)',
                    hintText: '••••••••',
                    prefixIcon: Icons.lock_outline,
                    obscureText: true,
                    validator: (v) => (v == null || v.length < 8)
                        ? 'Minimal 8 karakter (huruf & angka)'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: confirmCtrl,
                    labelText: 'Konfirmasi Password',
                    hintText: '••••••••',
                    prefixIcon: Icons.lock_reset_outlined,
                    obscureText: true,
                    validator: (v) => v != passCtrl.text
                        ? 'Konfirmasi password tidak cocok'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        submitting = true;
                        errorMsg = null;
                      });
                      try {
                        await ref
                            .read(storeAdminRepositoryProvider)
                            .createAdmin(
                              fullName: nameCtrl.text,
                              email: emailCtrl.text,
                              phoneNumber: phoneCtrl.text,
                              password: passCtrl.text,
                              passwordConfirmation: confirmCtrl.text,
                            );
                        ref.invalidate(storeAdminsListProvider);
                        ref.invalidate(superAdminBusinessDashboardProvider);
                        ref.invalidate(saAuditLogsProvider);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Admin Toko "${nameCtrl.text.trim()}" berhasil dibuat dan tersimpan di database.',
                            ),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } on ApiException catch (e) {
                        setDialogState(() {
                          submitting = false;
                          errorMsg = e.displayMessage;
                        });
                      } catch (_) {
                        setDialogState(() {
                          submitting = false;
                          errorMsg = 'Gagal membuat akun Admin Toko.';
                        });
                      }
                    },
              child: Text(submitting ? 'Menyimpan...' : 'Simpan Admin'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditAdminDialog(StoreAdminAccount admin) {
    final nameCtrl = TextEditingController(text: admin.fullName);
    final emailCtrl = TextEditingController(text: admin.email);
    final phoneCtrl = TextEditingController(text: admin.phoneNumber);
    final formKey = GlobalKey<FormState>();
    bool submitting = false;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Edit Profil Admin Toko'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (errorMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(errorMsg!,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.error)),
                  ),
                AppTextField(
                  controller: nameCtrl,
                  labelText: 'Nama Lengkap',
                  prefixIcon: Icons.badge_outlined,
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Nama wajib diisi'
                      : null,
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: emailCtrl,
                  labelText: 'Email',
                  prefixIcon: Icons.email_outlined,
                  validator: (v) => (v == null || !v.contains('@'))
                      ? 'Email tidak valid'
                      : null,
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: phoneCtrl,
                  labelText: 'No. HP',
                  prefixIcon: Icons.phone_outlined,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        submitting = true;
                        errorMsg = null;
                      });
                      try {
                        await ref
                            .read(storeAdminRepositoryProvider)
                            .updateAdmin(
                              idUser: admin.idUser,
                              fullName: nameCtrl.text,
                              email: emailCtrl.text,
                              phoneNumber: phoneCtrl.text,
                            );
                        ref.invalidate(storeAdminsListProvider);
                        ref.invalidate(saAuditLogsProvider);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profil Admin Toko diperbarui.'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } on ApiException catch (e) {
                        setDialogState(() {
                          submitting = false;
                          errorMsg = e.displayMessage;
                        });
                      }
                    },
              child: Text(submitting ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleAdminStatus(StoreAdminAccount admin) async {
    final nextActive = !admin.isActive;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          nextActive ? 'Aktifkan Admin Toko?' : 'Nonaktifkan Admin Toko?',
        ),
        content: Text(
          nextActive
              ? 'Aktifkan kembali akun "${admin.fullName}"? Sesi lama tetap dicabut sehingga admin harus login ulang.'
              : 'Menonaktifkan "${admin.fullName}" akan langsung mencabut seluruh sesi aktif dan memblokir login berikutnya. Riwayat operasional tetap terjaga.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: nextActive ? AppColors.success : AppColors.error,
              foregroundColor: AppColors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(nextActive ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref.read(storeAdminRepositoryProvider).setAdminActiveStatus(
            idUser: admin.idUser,
            isActive: nextActive,
          );
      ref.invalidate(storeAdminsListProvider);
      ref.invalidate(superAdminBusinessDashboardProvider);
      ref.invalidate(saAuditLogsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextActive
                ? 'Akun "${admin.fullName}" telah diaktifkan kembali.'
                : 'Akun "${admin.fullName}" dinonaktifkan & seluruh sesi dicabut.',
          ),
          backgroundColor: nextActive ? AppColors.success : AppColors.info,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.displayMessage),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _showResetPasswordDialog(StoreAdminAccount admin) {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Reset Password Admin'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Atur password sementara untuk "${admin.fullName}". Sesi lama akan dicabut otomatis.',
                  style: const TextStyle(fontSize: 12, color: AppColors.grey700),
                ),
                const SizedBox(height: 12),
                if (errorMsg != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(errorMsg!,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.error)),
                  ),
                AppTextField(
                  controller: passCtrl,
                  labelText: 'Password Baru (min 8, huruf & angka)',
                  prefixIcon: Icons.lock_outline,
                  obscureText: true,
                  validator: (v) =>
                      (v == null || v.length < 8) ? 'Minimal 8 karakter' : null,
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: confirmCtrl,
                  labelText: 'Konfirmasi Password Baru',
                  prefixIcon: Icons.lock_reset_outlined,
                  obscureText: true,
                  validator: (v) =>
                      v != passCtrl.text ? 'Password tidak cocok' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() {
                        submitting = true;
                        errorMsg = null;
                      });
                      try {
                        final msg = await ref
                            .read(storeAdminRepositoryProvider)
                            .resetAdminPassword(
                              idUser: admin.idUser,
                              password: passCtrl.text,
                              passwordConfirmation: confirmCtrl.text,
                            );
                        ref.invalidate(saAuditLogsProvider);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(msg),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } on ApiException catch (e) {
                        setDialogState(() {
                          submitting = false;
                          errorMsg = e.displayMessage;
                        });
                      }
                    },
              child: Text(submitting ? 'Memproses...' : 'Reset Password'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminsAsync = ref.watch(storeAdminsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manajemen Admin Toko'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Cari nama atau email Admin Toko...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          ref.read(storeAdminSearchProvider.notifier).state = '';
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (val) {
                ref.read(storeAdminSearchProvider.notifier).state = val.trim();
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(storeAdminsListProvider);
                try {
                  await ref.read(storeAdminsListProvider.future);
                } catch (_) {}
              },
              child: adminsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 60),
                    const Icon(Icons.cloud_off_rounded,
                        size: 52, color: AppColors.error),
                    const SizedBox(height: 12),
                    Text('Gagal memuat Admin Toko: $err',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    Center(
                      child: ElevatedButton.icon(
                        onPressed: () => ref.invalidate(storeAdminsListProvider),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    ),
                  ],
                ),
                data: (admins) {
                  if (admins.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 40),
                        EmptyState(
                          icon: Icons.people_outline,
                          title: 'Belum ada Admin Toko',
                          subtitle:
                              'Tambahkan staf Admin Toko nyata yang tersimpan di MariaDB.',
                          buttonText: 'Tambah Admin Toko',
                          onButtonPressed: _showCreateAdminDialog,
                        ),
                      ],
                    );
                  }

                  final activeCount = admins.where((a) => a.isActive).length;

                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.lightPink,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.shield_outlined,
                                color: AppColors.primary, size: 28),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '$activeCount aktif dari ${admins.length} akun Admin Toko. Penonaktifan langsung mencabut seluruh sesi aktif.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.darkText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...admins.map((admin) {
                        final initial = admin.fullName.isNotEmpty
                            ? admin.fullName[0].toUpperCase()
                            : 'A';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: admin.isActive
                                      ? AppColors.lightPink
                                      : AppColors.grey200,
                                  child: Text(
                                    initial,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: admin.isActive
                                          ? AppColors.primary
                                          : AppColors.grey500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              admin.fullName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: (admin.isActive
                                                      ? AppColors.success
                                                      : AppColors.error)
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              admin.isActive
                                                  ? 'Aktif'
                                                  : 'Nonaktif',
                                              style: TextStyle(
                                                color: admin.isActive
                                                    ? AppColors.success
                                                    : AppColors.error,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        admin.email,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.grey700,
                                        ),
                                      ),
                                      if (admin.phoneNumber.isNotEmpty)
                                        Text(
                                          admin.phoneNumber,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.grey500,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _showEditAdminDialog(admin);
                                    } else if (value == 'toggle') {
                                      _toggleAdminStatus(admin);
                                    } else if (value == 'reset') {
                                      _showResetPasswordDialog(admin);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit Profil'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'reset',
                                      child: Text('Reset Password Sementara'),
                                    ),
                                    PopupMenuItem(
                                      value: 'toggle',
                                      child: Text(
                                        admin.isActive
                                            ? 'Nonaktifkan Akun'
                                            : 'Aktifkan Kembali',
                                        style: TextStyle(
                                          color: admin.isActive
                                              ? AppColors.error
                                              : AppColors.success,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        tooltip: 'Tambah Admin Toko',
        onPressed: _showCreateAdminDialog,
        child: const Icon(Icons.person_add),
      ),
    );
  }
}
