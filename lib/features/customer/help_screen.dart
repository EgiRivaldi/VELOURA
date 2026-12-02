import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pusat Bantuan'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Banner CS Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.accent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.headset_mic, color: AppColors.white, size: 28),
                    SizedBox(width: 12),
                    Text(
                      'Butuh Bantuan Langsung?',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Tim customer service VELOURA siap melayani pertanyaan seputar stok produk, alur pembayaran, dan pengambilan di toko.',
                  style: TextStyle(color: AppColors.white, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Menghubungkan ke WhatsApp CS VELOURA (0812-3456-7890)...'),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('Chat WhatsApp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.white,
                        foregroundColor: AppColors.primary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Panggilan telepon ke Toko: (0721) 789012'),
                            backgroundColor: AppColors.grey700,
                          ),
                        );
                      },
                      icon: const Icon(Icons.call_outlined,
                          size: 18, color: AppColors.white),
                      label: const Text(
                        'Telepon',
                        style: TextStyle(color: AppColors.white),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.white),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // FAQ Accordion
          const Text(
            'Pertanyaan Sering Diajukan (FAQ)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 12),

          _buildFaqItem(
            question: 'Bagaimana cara mengambil pesanan di toko (Click & Collect)?',
            answer:
                '1. Pesan dan bayar pesanan secara online di aplikasi.\n'
                '2. Setelah pembayaran terverifikasi, Anda akan mendapatkan Kode Pickup 6 karakter (contoh: TWL-7K4P9Q).\n'
                '3. Datang ke toko fisik VELOURA.\n'
                '4. Tunjukkan Kode Pickup atau QR code ke kasir/staf untuk mengambil barang Anda.',
          ),
          _buildFaqItem(
            question: 'Di mana lokasi toko fisik VELOURA?',
            answer:
                'Toko beralamat di Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung (tepat di depan Mall Boemi Kedaton). Buka setiap hari dari pukul 09.00 hingga 21.00 WIB.',
          ),
          _buildFaqItem(
            question: 'Berapa lama batas waktu pembayaran pesanan?',
            answer:
                'Batas waktu pembayaran adalah 24 jam setelah pesanan dibuat. Jika melewati batas waktu tersebut, pesanan otomatis kedaluwarsa dan stok barang akan dilepas kembali ke katalog toko.',
          ),
          _buildFaqItem(
            question: 'Bisa mencoba ukuran sepatu/sandal saat mengambil di toko?',
            answer:
                'Tentu saja! Konsep Click & Collect toko fisik kami memungkinkan Anda mencoba barang langsung di tempat. Jika ukuran kurang pas, Anda dapat menukar dengan stok varian ukuran lain yang tersedia di toko fisik.',
          ),
          _buildFaqItem(
            question: 'Metode pembayaran apa saja yang bisa digunakan?',
            answer:
                'Kami menyediakan metode pembayaran digital instan menggunakan QRIS yang mendukung seluruh e-wallet dan mobile banking.',
          ),
          _buildFaqItem(
            question: 'Apakah pesanan yang belum dibayar bisa dibatalkan?',
            answer:
                'Bisa. Anda dapat membatalkan pesanan di halaman Detail Pesanan selama statusnya masih "Menunggu Pembayaran". Setelah dibatalkan, reservasi stok akan dikembalikan secara otomatis.',
          ),

          const SizedBox(height: 24),
          // Info Jam Operasional
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: AppColors.lightPink,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.storefront, color: AppColors.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'VELOURA Store',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Buka Senin - Minggu | 09:00 - 21:00 WIB',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.grey700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaqItem({required String question, required String answer}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        title: Text(
          question,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.darkText,
          ),
        ),
        iconColor: AppColors.primary,
        collapsedIconColor: AppColors.grey500,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(
            answer,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.grey700,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

