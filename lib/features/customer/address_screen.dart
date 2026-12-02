import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/app_text_field.dart';
import '../../data/models/address_model.dart';
import 'providers/address_provider.dart';

class AddressScreen extends ConsumerWidget {
  const AddressScreen({super.key});

  void _showAddAddressSheet(BuildContext context, WidgetRef ref) {
    final labelCtrl = TextEditingController(text: 'Rumah');
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final districtCtrl = TextEditingController(text: 'Kedaton');
    final cityCtrl = TextEditingController(text: 'Bandar Lampung');
    final postalCtrl = TextEditingController(text: '35141');
    bool isPrimary = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tambah Alamat Baru',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkText,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: labelCtrl,
                    labelText: 'Label Alamat (Contoh: Rumah, Kantor)',
                    hintText: 'Rumah / Kantor',
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: nameCtrl,
                    labelText: 'Nama Penerima',
                    hintText: 'Masukkan nama penerima',
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: phoneCtrl,
                    labelText: 'Nomor Telepon',
                    hintText: '08xxxxxxxxxx',
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: addressCtrl,
                    labelText: 'Alamat Lengkap',
                    hintText: 'Nama jalan, nomor rumah, RT/RW',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: districtCtrl,
                          labelText: 'Kecamatan',
                          hintText: 'Kedaton',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppTextField(
                          controller: postalCtrl,
                          labelText: 'Kode Pos',
                          hintText: '35141',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    title: const Text(
                      'Jadikan Alamat Utama',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    value: isPrimary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) {
                      setModalState(() => isPrimary = val);
                    },
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    text: 'Simpan Alamat',
                    onPressed: () {
                      if (nameCtrl.text.trim().isEmpty ||
                          addressCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Nama dan alamat lengkap wajib diisi'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                        return;
                      }

                      final newAddr = AddressModel(
                        idAddress:
                            'addr_${DateTime.now().millisecondsSinceEpoch}',
                        label: labelCtrl.text.trim().isEmpty
                            ? 'Rumah'
                            : labelCtrl.text.trim(),
                        receiverName: nameCtrl.text.trim(),
                        phoneNumber: phoneCtrl.text.trim(),
                        fullAddress: addressCtrl.text.trim(),
                        district: districtCtrl.text.trim(),
                        city: cityCtrl.text.trim(),
                        postalCode: postalCtrl.text.trim(),
                        isPrimary: isPrimary,
                      );

                      ref.read(addressListProvider.notifier).addAddress(newAddr);
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Alamat baru berhasil ditambahkan!'),
                          backgroundColor: AppColors.primary,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Alamat'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Banner Lokasi Toko Fisik (Click & Collect Point)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.1),
                  AppColors.lightPink,
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.storefront, color: AppColors.primary, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'Toko Fisik VELOURA',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung (Sebelah Boemi Kedaton Mall)',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.darkText,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: const [
                    Icon(Icons.access_time, size: 14, color: AppColors.grey700),
                    SizedBox(width: 4),
                    Text(
                      'Buka Setiap Hari: 09.00 - 21.00 WIB',
                      style: TextStyle(fontSize: 12, color: AppColors.grey700),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Titik Utama Pengambilan Barang (Click & Collect)',
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Header Alamat Pengguna
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Alamat Tersimpan (${addresses.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkText,
                ),
              ),
              TextButton.icon(
                onPressed: () => _showAddAddressSheet(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tambah'),
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (addresses.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(Icons.location_off_outlined,
                      size: 48, color: AppColors.grey500),
                  const SizedBox(height: 12),
                  const Text(
                    'Belum ada alamat tersimpan',
                    style: TextStyle(color: AppColors.grey700),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => _showAddAddressSheet(context, ref),
                    child: const Text('Tambah Alamat Pertama'),
                  ),
                ],
              ),
            )
          else
            ...addresses.map((addr) {
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: addr.isPrimary
                        ? AppColors.primary
                        : AppColors.grey300.withValues(alpha: 0.5),
                    width: addr.isPrimary ? 1.5 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            addr.label.toLowerCase().contains('kantor')
                                ? Icons.business
                                : Icons.home,
                            color: addr.isPrimary
                                ? AppColors.primary
                                : AppColors.grey700,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            addr.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const Spacer(),
                          if (addr.isPrimary)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Utama',
                                style: TextStyle(
                                  color: AppColors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${addr.receiverName} • ${addr.phoneNumber}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppColors.darkText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${addr.fullAddress}, ${addr.district}, ${addr.city} ${addr.postalCode}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.grey700,
                          height: 1.3,
                        ),
                      ),
                      if (addr.notes != null && addr.notes!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Catatan: ${addr.notes}',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: AppColors.grey500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (!addr.isPrimary)
                            TextButton(
                              onPressed: () {
                                ref
                                    .read(addressListProvider.notifier)
                                    .setPrimary(addr.idAddress);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        '${addr.label} dijadikan alamat utama'),
                                    backgroundColor: AppColors.primary,
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primary,
                              ),
                              child: const Text('Jadikan Utama'),
                            ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: AppColors.error, size: 20),
                            tooltip: 'Hapus Alamat',
                            onPressed: () {
                              ref
                                  .read(addressListProvider.notifier)
                                  .deleteAddress(addr.idAddress);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Alamat berhasil dihapus'),
                                  backgroundColor: AppColors.grey700,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: PrimaryButton(
            text: 'Tambah Alamat Baru',
            icon: Icons.add_location_alt_outlined,
            onPressed: () => _showAddAddressSheet(context, ref),
          ),
        ),
      ),
    );
  }
}

