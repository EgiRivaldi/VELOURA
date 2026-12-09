import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/intro_video_widget.dart';
import 'auth_provider.dart';
import 'login_transition_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;
  Timer? _navTimer;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();

    _fadeAnim = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    // Otomatis pindah setelah intro selesai (~3.2 detik), memulihkan sesi aktif jika ada
    _navTimer = Timer(const Duration(milliseconds: 3200), _goToNext);
  }

  Future<void> _goToNext() async {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _navTimer?.cancel();

    final restoredUser =
        await ref.read(authSessionControllerProvider).restoreSession();
    if (!mounted) return;
    if (restoredUser != null) {
      context.go(targetRouteForRole(restoredUser.role));
      return;
    }

    context.go('/login');
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Animasi Logo Intro VELOURA Transparan & Proporsional
                  SizedBox(
                    width: 210,
                    height: 210,
                    child: IntroVideoWidget(
                      width: 210,
                      height: 210,
                      onFinished: _goToNext,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Nama Brand Aplikasi
                  Text(
                    AppConstants.appName,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                      letterSpacing: 0.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),

                  // Tagline Aplikasi
                  Text(
                    AppConstants.appTagline,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                      letterSpacing: 0.8,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // Indikator Loading Lembut
                  SizedBox(
                    width: 44,
                    child: LinearProgressIndicator(
                      backgroundColor: AppColors.lightPink,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                      borderRadius: BorderRadius.circular(8),
                      minHeight: 3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
