import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

class IntroVideoWidget extends StatefulWidget {
  final VoidCallback onFinished;
  final double? width;
  final double? height;

  const IntroVideoWidget({
    super.key,
    required this.onFinished,
    this.width,
    this.height,
  });

  @override
  State<IntroVideoWidget> createState() => _IntroVideoWidgetState();
}

class _IntroVideoWidgetState extends State<IntroVideoWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();

    _scaleAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnim,
      child: SizedBox(
        width: widget.width ?? 210,
        height: widget.height ?? 210,
        child: Image.asset(
          AppConstants.brandLogoPath,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(
            Icons.shopping_bag_rounded,
            size: 80,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}
