import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/core/widgets/app_logo_widget.dart';
import 'package:twinslady_kedaton/core/widgets/app_text_field.dart';
import 'package:twinslady_kedaton/core/widgets/primary_button.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';
import 'auth_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _requestFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isSubmittingRequest = false;
  bool _isSubmittingReset = false;
  bool _showResetForm = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _statusNotice;
  bool _isGoogleRecoveryNotice = false;

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRequestReset() async {
    if (!_requestFormKey.currentState!.validate()) return;
    setState(() {
      _isSubmittingRequest = true;
      _statusNotice = null;
      _isGoogleRecoveryNotice = false;
    });

    try {
      final result = await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(_emailController.text.trim());
      if (!mounted) return;
      setState(() {
        _statusNotice = result.message;
        _showResetForm = true;
      });
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _statusNotice = e.message;
        _isGoogleRecoveryNotice = e.code == 'google_account_recovery';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmittingRequest = false);
      }
    }
  }

  Future<void> _handleConfirmReset() async {
    if (!_resetFormKey.currentState!.validate()) return;
    setState(() => _isSubmittingReset = true);

    try {
      await ref.read(authRepositoryProvider).resetPassword(
            token: _tokenController.text.trim(),
            email: _emailController.text.trim(),
            password: _newPasswordController.text,
            passwordConfirmation: _confirmPasswordController.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kata sandi berhasil diperbarui. Silakan masuk dengan kata sandi baru.',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      context.pop();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmittingReset = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lupa Password'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              const Center(child: AppLogoWidget(size: 72)),
              const SizedBox(height: 16),
              Text(
                'Pemulihan Kata Sandi',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Masukkan email akun lokal VELOURA Anda untuk meminta token reset kata sandi.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.grey500,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Form(
                key: _requestFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      controller: _emailController,
                      hintText: 'Email terdaftar',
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
                    PrimaryButton(
                      text: 'Kirim Permintaan Reset',
                      isLoading: _isSubmittingRequest,
                      onPressed: _handleRequestReset,
                    ),
                  ],
                ),
              ),
              if (_statusNotice != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _isGoogleRecoveryNotice
                        ? AppColors.warning.withValues(alpha: 0.12)
                        : AppColors.lightPink,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isGoogleRecoveryNotice
                          ? AppColors.warning
                          : AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _statusNotice!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.darkText,
                          height: 1.4,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextButton(
                onPressed: () =>
                    setState(() => _showResetForm = !_showResetForm),
                child: Text(
                  _showResetForm
                      ? 'Sembunyikan form token reset'
                      : 'Sudah memiliki token reset? Masukkan di sini',
                ),
              ),
              if (_showResetForm) ...[
                const SizedBox(height: 8),
                Form(
                  key: _resetFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        controller: _tokenController,
                        hintText: 'Token Reset Password',
                        prefixIcon: Icons.vpn_key_outlined,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Token reset wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: _newPasswordController,
                        hintText: 'Password Baru (minimal 8 karakter)',
                        prefixIcon: Icons.lock_outline,
                        obscureText: _obscureNew,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureNew
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _obscureNew = !_obscureNew),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Password baru wajib diisi';
                          }
                          if (v.length < 8) return 'Minimal 8 karakter';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: _confirmPasswordController,
                        hintText: 'Konfirmasi Password Baru',
                        prefixIcon: Icons.lock_outline,
                        obscureText: _obscureConfirm,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Konfirmasi password wajib diisi';
                          }
                          if (v != _newPasswordController.text) {
                            return 'Password tidak cocok';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        text: 'Simpan Kata Sandi Baru',
                        isLoading: _isSubmittingReset,
                        onPressed: _handleConfirmReset,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
