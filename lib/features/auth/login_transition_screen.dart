import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/constants/app_constants.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/core/widgets/app_logo_widget.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';

class LoginTransitionArgs {
  final String targetRoute;
  final String userName;
  final String role;

  const LoginTransitionArgs({
    required this.targetRoute,
    required this.userName,
    required this.role,
  });
}

class LoginTransitionScreen extends StatefulWidget {
  final LoginTransitionArgs args;

  const LoginTransitionScreen({
    super.key,
    required this.args,
  });

  @override
  State<LoginTransitionScreen> createState() => _LoginTransitionScreenState();
}

class _LoginTransitionScreenState extends State<LoginTransitionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  late final Animation<double> _badgeScale;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;
  late final Animation<double> _progressValue;

  Timer? _navTimer;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );

    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.42, curve: Curves.easeOutBack),
      ),
    );

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
      ),
    );

    _ringScale = Tween<double>(begin: 0.85, end: 1.55).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.12, 0.68, curve: Curves.easeOutCubic),
      ),
    );

    _ringOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.55)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.55, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 70,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.12, 0.68),
      ),
    );

    _badgeScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.56, curve: Curves.easeOutBack),
      ),
    );

    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.24, 0.58, curve: Curves.easeOut),
      ),
    );

    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.24, 0.62, curve: Curves.easeOutCubic),
      ),
    );

    _progressValue = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.32, 0.96, curve: Curves.easeInOutCubic),
      ),
    );

    _controller.forward();
    _navTimer = Timer(const Duration(milliseconds: 1450), _navigateToTarget);
  }

  void _navigateToTarget() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _navTimer?.cancel();
    context.go(widget.args.targetRoute);
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  String _roleSubtitle() {
    switch (widget.args.role) {
      case UserRole.admin:
        return 'Membuka panel Admin Toko ${AppConstants.appName}...';
      case UserRole.superAdmin:
        return 'Membuka Owner Monitoring Panel ${AppConstants.appName}...';
      default:
        return 'Menyiapkan koleksi ${AppConstants.appName} untukmu...';
    }
  }

  String _roleChipLabel() {
    switch (widget.args.role) {
      case UserRole.admin:
        return 'Admin Toko';
      case UserRole.superAdmin:
        return 'Super Admin';
      default:
        return 'Member ${AppConstants.appName}';
    }
  }

  IconData _roleBadgeIcon() {
    switch (widget.args.role) {
      case UserRole.admin:
        return Icons.storefront_rounded;
      case UserRole.superAdmin:
        return Icons.verified_user_rounded;
      default:
        return Icons.check_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final displayName = widget.args.userName.trim();
    final greeting =
        displayName.isEmpty ? 'Selamat Datang' : 'Selamat Datang, $displayName';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final logoScaleVal = reduceMotion ? 1.0 : _logoScale.value;
                  final logoOpacityVal = reduceMotion ? 1.0 : _logoOpacity.value;
                  final ringScaleVal = reduceMotion ? 1.0 : _ringScale.value;
                  final ringOpacityVal = reduceMotion ? 0.0 : _ringOpacity.value;
                  final badgeScaleVal = reduceMotion ? 1.0 : _badgeScale.value;
                  final textOpacityVal = reduceMotion ? 1.0 : _textOpacity.value;
                  final textSlideVal =
                      reduceMotion ? Offset.zero : _textSlide.value;
                  final progressVal = reduceMotion ? 1.0 : _progressValue.value;

                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 140,
                        height: 140,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (ringOpacityVal > 0.01)
                              Transform.scale(
                                scale: ringScaleVal,
                                child: Opacity(
                                  opacity: ringOpacityVal,
                                  child: Container(
                                    width: 108,
                                    height: 108,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.primary,
                                        width: 2.2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Opacity(
                              opacity: logoOpacityVal,
                              child: Transform.scale(
                                scale: logoScaleVal,
                                child: const AppLogoWidget(
                                  size: 104,
                                  borderColor: AppColors.lightPink,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 16,
                              bottom: 16,
                              child: Transform.scale(
                                scale: badgeScaleVal,
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.white,
                                      width: 2.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.28),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    _roleBadgeIcon(),
                                    size: 17,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Opacity(
                        opacity: textOpacityVal,
                        child: SlideTransition(
                          position: AlwaysStoppedAnimation(textSlideVal),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lightPink,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _roleChipLabel(),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.accent,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                greeting,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.darkText,
                                    ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _roleSubtitle(),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: AppColors.grey700,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: 148,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: progressVal,
                            minHeight: 4,
                            backgroundColor: AppColors.lightPink,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String targetRouteForRole(String role) {
  switch (role) {
    case UserRole.admin:
      return AppRoutes.admin;
    case UserRole.superAdmin:
      return AppRoutes.superAdmin;
    default:
      return AppRoutes.customer;
  }
}
