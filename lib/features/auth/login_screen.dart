import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/constants/app_constants.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/core/widgets/app_logo_widget.dart';
import 'package:twinslady_kedaton/core/widgets/app_text_field.dart';
import 'package:twinslady_kedaton/core/widgets/primary_button.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';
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
    if (ref.read(authLoadingProvider)) return;

    ref.read(authLoadingProvider.notifier).state = true;
    try {
      final repo = ref.read(authRepositoryProvider);
      final user = await repo.login(
        _emailController.text.trim(),
        _passwordController.text,
        portal: UserRole.customer,
      );

      if (!mounted) return;

      if (user != null) {
        ref.read(currentUserProvider.notifier).state = user;
        ref.read(authSessionCheckedProvider.notifier).state = true;
        _navigateByRole(user);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email atau kata sandi tidak valid.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } on AuthFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor:
              e.code == 'portal_mismatch' ? AppColors.warning : AppColors.error,
        ),
      );
    } finally {
      ref.read(authLoadingProvider.notifier).state = false;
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

  Future<void> _handleGoogleLogin() async {
    if (ref.read(authLoadingProvider) || _isGoogleLoading) return;

    setState(() => _isGoogleLoading = true);
    ref.read(authLoadingProvider.notifier).state = true;
    try {
      final result =
          await ref.read(authSessionControllerProvider).signInWithGoogle();
      if (!mounted) return;
      _navigateByRole(result.user);
    } on GoogleAccountLinkingRequired catch (linkReq) {
      if (!mounted) return;
      await _showAccountLinkingDialog(linkReq);
    } on GoogleAuthFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: e.isCancelled ? AppColors.grey700 : AppColors.error,
        ),
      );
    } on AuthFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      ref.read(authLoadingProvider.notifier).state = false;
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  Future<void> _showAccountLinkingDialog(
    GoogleAccountLinkingRequired request,
  ) async {
    final passwordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLinking = false;
    String? errorText;

    final linkedUser = await showDialog<UserModel>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Tautkan Akun Google'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.message,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: 'Password akun ${request.email}',
                        errorText: errorText,
                      ),
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Password wajib diisi'
                          : null,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isLinking
                      ? null
                      : () async {
                          await ref.read(googleAuthServiceProvider).signOut();
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        },
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: isLinking
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() {
                            isLinking = true;
                            errorText = null;
                          });
                          try {
                            final user = await ref
                                .read(authSessionControllerProvider)
                                .confirmGoogleAccountLinking(
                                  idToken: request.idToken,
                                  password: passwordController.text,
                                );
                            if (dialogCtx.mounted) {
                              Navigator.pop(dialogCtx, user);
                            }
                          } on AuthFailure catch (e) {
                            setDialogState(() {
                              isLinking = false;
                              errorText = e.message;
                            });
                          }
                        },
                  child: Text(isLinking ? 'Menautkan...' : 'Konfirmasi'),
                ),
              ],
            );
          },
        );
      },
    );

    passwordController.dispose();

    if (linkedUser != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun Google berhasil ditautkan ke akun VELOURA Anda.'),
          backgroundColor: AppColors.primary,
        ),
      );
      _navigateByRole(linkedUser);
    }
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
                    if (v == null || v.trim().isEmpty) {
                      return 'Email wajib diisi';
                    }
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
                    onPressed: () => context.push(AppRoutes.forgotPassword),
                    child: const Text('Lupa Password?'),
                  ),
                ),
                const SizedBox(height: 8),
                PrimaryButton(
                  text: 'Masuk',
                  isLoading: isLoading && !_isGoogleLoading,
                  onPressed: isLoading ? null : _handleLogin,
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
                const SizedBox(height: 28),
                Center(
                  child: InkWell(
                    onTap: () => context.push('/admin-login'),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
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
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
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
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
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
