import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/core/constants/app_constants.dart';
import 'package:twinslady_kedaton/core/widgets/app_logo_widget.dart';
import 'package:twinslady_kedaton/core/widgets/app_text_field.dart';
import 'package:twinslady_kedaton/core/widgets/primary_button.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'auth_provider.dart';
import 'google_auth_service.dart';
import 'login_transition_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isGoogleLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    ref.read(authLoadingProvider.notifier).state = true;

    final repo = ref.read(authRepositoryProvider);
    final user = await repo.login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    ref.read(authLoadingProvider.notifier).state = false;

    if (user != null && mounted) {
      ref.read(currentUserProvider.notifier).state = user;
      _navigateByRole(user);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email atau password tidak ditemukan (demo)'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _navigateByRole(UserModel user) {
    context.go(
      AppRoutes.authTransition,
      extra: LoginTransitionArgs(
        targetRoute: targetRouteForRole(user.role),
        userName: user.name,
        role: user.role,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authLoadingProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 48),
                // Official VELOURA Brand Logo
                const Center(
                  child: AppLogoWidget(size: 96),
                ),
                const SizedBox(height: 24),
                Text(
                  'Selamat Datang',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Masuk ke ${AppConstants.appName}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.grey500,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 36),
                AppTextField(
                  controller: _emailController,
                  hintText: 'Email',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Email wajib diisi';
                    if (!v.contains('@')) return 'Format email tidak valid';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _passwordController,
                  hintText: 'Password',
                  prefixIcon: Icons.lock_outline,
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password wajib diisi';
                    if (v.length < 4) return 'Minimal 4 karakter';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Fitur lupa password belum tersedia'),
                        ),
                      );
                    },
                    child: const Text('Lupa Password?'),
                  ),
                ),
                const SizedBox(height: 8),
                PrimaryButton(
                  text: 'Masuk',
                  isLoading: isLoading,
                  onPressed: _handleLogin,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'atau',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 20),
                // Google login button
                _SocialButton(
                  icon: Icons.g_mobiledata,
                  label: _isGoogleLoading
                      ? 'Menghubungkan ke Google...'
                      : 'Lanjutkan dengan Google',
                  isLoading: _isGoogleLoading,
                  onTap: isLoading ? null : _handleGoogleLogin,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Belum punya akun? ',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    GestureDetector(
                      onTap: () => context.push('/register'),
                      child: Text(
                        'Daftar',
                        style:
                            Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                    ),
                  ],
                ),
                // Jarak terpisah dengan bagian atasnya sesuai permintaan user
                const SizedBox(height: 28),
                Center(
                  child: InkWell(
                    onTap: () => context.push('/admin-login'),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.admin_panel_settings_outlined,
                            size: 14,
                            color: AppColors.grey500,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Masuk Admin',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.grey700,
                                  decoration: TextDecoration.underline,
                                  decorationColor: AppColors.grey500,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // Demo mode selector
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.lightPink,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.secondary.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.science_outlined,
                              color: AppColors.accent, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Mode Demo (Development Only)',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accent,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _DemoRoleButton(
                        role: 'Customer',
                        subtitle: 'Lihat dashboard pelanggan',
                        icon: Icons.person_outline,
                        onTap: () => _loginDemoRole(UserRole.customer),
                      ),
                      const SizedBox(height: 8),
                      _DemoRoleButton(
                        role: 'Admin',
                        subtitle: 'Lihat dashboard admin toko',
                        icon: Icons.store_outlined,
                        onTap: () => _loginDemoRole(UserRole.admin),
                      ),
                      const SizedBox(height: 8),
                      _DemoRoleButton(
                        role: 'Super Admin',
                        subtitle: 'Lihat dashboard super admin',
                        icon: Icons.admin_panel_settings_outlined,
                        onTap: () => _loginDemoRole(UserRole.superAdmin),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleGoogleLogin() async {
    if (ref.read(authLoadingProvider) || _isGoogleLoading) return;

    setState(() => _isGoogleLoading = true);
    ref.read(authLoadingProvider.notifier).state = true;
    try {
      final outcome =
          await ref.read(googleAuthServiceProvider).signInWithGoogle();
      if (!mounted) return;
      ref.read(currentUserProvider.notifier).state = outcome.user;
      if (outcome.syncNotice != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(outcome.syncNotice!),
            backgroundColor: AppColors.primary,
          ),
        );
      }
      _navigateByRole(outcome.user);
    } on GoogleAuthFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: e.isCancelled ? AppColors.grey700 : AppColors.error,
        ),
      );
    } finally {
      ref.read(authLoadingProvider.notifier).state = false;
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  Future<void> _loginDemoRole(String role) async {
    ref.read(authLoadingProvider.notifier).state = true;
    final repo = ref.read(authRepositoryProvider);
    final user = await repo.loginAsRole(role);
    ref.read(authLoadingProvider.notifier).state = false;
    if (mounted) {
      ref.read(currentUserProvider.notifier).state = user;
      _navigateByRole(user);
    }
  }
}

class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  const _SocialButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: isLoading ? null : onTap,
      icon: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            )
          : Icon(icon, size: 22),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.darkText,
        side: const BorderSide(color: AppColors.grey300),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

class _DemoRoleButton extends StatelessWidget {
  final String role;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _DemoRoleButton({
    required this.role,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                          ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios,
                  size: 14, color: AppColors.grey500),
            ],
          ),
        ),
      ),
    );
  }
}
