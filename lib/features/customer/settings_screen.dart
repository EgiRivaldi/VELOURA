import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_text_field.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pickupAlerts = true;
  bool _promoAlerts = true;
  bool _soundVibrate = true;
  bool _biometrics = false;

  void _showChangePasswordDialog() {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Ubah Kata Sandi',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: oldPassCtrl,
                labelText: 'Kata Sandi Saat Ini',
                hintText: 'Masukkan sandi lama',
                obscureText: true,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: newPassCtrl,
                labelText: 'Kata Sandi Baru',
                hintText: 'Minimal 8 karakter',
                obscureText: true,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: confirmPassCtrl,
                labelText: 'Konfirmasi Sandi Baru',
                hintText: 'Ulangi sandi baru',
                obscureText: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (newPassCtrl.text.trim().isEmpty ||
                  newPassCtrl.text.length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Kata sandi baru minimal 6 karakter'),
                    backgroundColor: AppColors.error,
                  ),
                );
                return;
              }
              if (newPassCtrl.text != confirmPassCtrl.text) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Konfirmasi kata sandi tidak cocok'),
                    backgroundColor: AppColors.error,
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Kata sandi berhasil diperbarui!'),
                  backgroundColor: AppColors.primary,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
            ),
            child: const Text('Simpan Sandi'),
          ),
        ],
      ),
    );
  }

  void _showInfoDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          content,
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Section Notifikasi
          _buildSectionHeader('Notifikasi & Pemberitahuan'),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.alarm_on, color: AppColors.primary),
                  title: const Text('Pengingat Pickup Barang'),
                  subtitle: const Text(
                      'Peringatan saat pesanan siap diambil dan hitung mundur kedaluwarsa'),
                  value: _pickupAlerts,
                  onChanged: (val) => setState(() => _pickupAlerts = val),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary:
                      const Icon(Icons.local_offer_outlined, color: AppColors.primary),
                  title: const Text('Promo & Diskon Baru'),
                  subtitle: const Text(
                      'Info penawaran koleksi tas, sepatu, dan sandal terbaru'),
                  value: _promoAlerts,
                  onChanged: (val) => setState(() => _promoAlerts = val),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary:
                      const Icon(Icons.volume_up_outlined, color: AppColors.primary),
                  title: const Text('Suara & Getar Notifikasi'),
                  value: _soundVibrate,
                  onChanged: (val) => setState(() => _soundVibrate = val),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Section Keamanan
          _buildSectionHeader('Keamanan & Privasi'),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.lock_outline, color: AppColors.primary),
                  title: const Text('Ubah Kata Sandi'),
                  subtitle: const Text('Perbarui kata sandi akun Anda secara berkala'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: _showChangePasswordDialog,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint, color: AppColors.primary),
                  title: const Text('Login Sidik Jari / Biometrik'),
                  subtitle: const Text('Masuk lebih cepat dengan biometrik'),
                  value: _biometrics,
                  onChanged: (val) => setState(() => _biometrics = val),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Section Preferensi & Cache
          _buildSectionHeader('Aplikasi & Penyimpanan'),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.language, color: AppColors.primary),
                  title: const Text('Bahasa'),
                  trailing: const Text(
                    'Bahasa Indonesia',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Aplikasi saat ini mendukung Bahasa Indonesia'),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.cleaning_services_outlined, color: AppColors.primary),
                  title: const Text('Bersihkan Cache Gambar'),
                  subtitle: const Text('Bebaskan ruang memori sementara'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Cache aplikasi berhasil dibersihkan!'),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Section Kebijakan & Info
          _buildSectionHeader('Tentang & Legal'),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading:
                      const Icon(Icons.description_outlined, color: AppColors.primary),
                  title: const Text('Syarat & Ketentuan Click & Collect'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () => _showInfoDialog(
                    'Syarat & Ketentuan',
                    '1. Pesanan Click & Collect harus diambil di toko fisik VELOURA.\n'
                        '2. Pembayaran harus diselesaikan maksimal 24 jam setelah checkout.\n'
                        '3. Tunjukkan Kode Pickup kepada kasir/staf saat mengambil barang.\n'
                        '4. Pelanggan diperbolehkan mencoba ukuran sepatu/sandal langsung di toko sebelum proses serah terima selesai.',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.privacy_tip_outlined, color: AppColors.primary),
                  title: const Text('Kebijakan Privasi'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () => _showInfoDialog(
                    'Kebijakan Privasi',
                    'VELOURA berkomitmen menjaga kerahasiaan data pribadi Anda. '
                        'Informasi akun, nomor telepon, dan riwayat pesanan hanya digunakan untuk kepentingan transaksi dan pengambilan barang di toko.',
                  ),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.info_outline, color: AppColors.primary),
                  title: Text('Versi Aplikasi'),
                  trailing: Text(
                    'v1.0.0 (Tahap 4B)',
                    style: TextStyle(color: AppColors.grey500),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: AppColors.grey700,
        ),
      ),
    );
  }
}

