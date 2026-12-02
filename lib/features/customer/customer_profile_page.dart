import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/core/widgets/user_avatar_widget.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';

class CustomerProfilePage extends ConsumerWidget {
  const CustomerProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile header
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  UserAvatarWidget(
                    avatarUrl: user?.avatarUrl,
                    initial: (user?.name ?? 'U').substring(0, 1).toUpperCase(),
                    radius: 30,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Pengguna',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.email ?? '',
                          style: const TextStyle(
                            color: AppColors.grey500,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _ProfileMenuItem(
            icon: Icons.edit_outlined,
            title: 'Edit Profil',
            onTap: () => context.push(AppRoutes.editProfile),
          ),
          _ProfileMenuItem(
            icon: Icons.location_on_outlined,
            title: 'Alamat',
            onTap: () => context.push(AppRoutes.address),
          ),
          _ProfileMenuItem(
            icon: Icons.favorite_outline,
            title: 'Wishlist',
            onTap: () => context.push(AppRoutes.wishlist),
          ),
          _ProfileMenuItem(
            icon: Icons.settings_outlined,
            title: 'Pengaturan',
            onTap: () => context.push(AppRoutes.settings),
          ),
          _ProfileMenuItem(
            icon: Icons.help_outline,
            title: 'Bantuan',
            onTap: () => context.push(AppRoutes.help),
          ),
          const SizedBox(height: 16),
          _ProfileMenuItem(
            icon: Icons.logout,
            title: 'Keluar',
            isDestructive: true,
            onTap: () async {
              await ref.read(authSessionControllerProvider).logout();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  const _ProfileMenuItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppColors.error : AppColors.darkText;
    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        leading: Icon(icon, color: color, size: 22),
        title: Text(
          title,
          style: TextStyle(color: color, fontWeight: FontWeight.w500),
        ),
        trailing:
            Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.grey500),
        onTap: onTap,
      ),
    );
  }
}
