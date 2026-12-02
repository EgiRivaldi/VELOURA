import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';

/// Frosted glass search input paired with [FloatingDock]: shares its 24px
/// capsule silhouette, perspective tilt, and spring response while keeping
/// focus and typing right inside the current screen.
class GlassSearchBar extends StatefulWidget {
  const GlassSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.onClear,
    this.onSubmitted,
    this.hintText = 'Cari tas, heels, sandal, dompet...',
    this.semanticsLabel = 'Cari produk di Beranda',
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final ValueChanged<String>? onSubmitted;
  final String hintText;
  final String semanticsLabel;

  @override
  State<GlassSearchBar> createState() => _GlassSearchBarState();
}

class _GlassSearchBarState extends State<GlassSearchBar>
    with SingleTickerProviderStateMixin {
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 20,
  );

  // Deep rose-plum (#4A333D) keeps >= 6.3:1 WCAG AA contrast across the frosted bar.
  static const Color _placeholderInk = Color(0xFF4A333D);

  late final AnimationController _lift = AnimationController.unbounded(
    vsync: this,
  );
  FocusNode? _internalFocusNode;
  bool _hovered = false;
  bool _focused = false;
  late bool _hasText = widget.controller.text.isNotEmpty;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  bool get _active => _hovered || _focused;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    _effectiveFocusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant GlassSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      _hasText = widget.controller.text.isNotEmpty;
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocusNode)?.removeListener(
        _handleFocusChanged,
      );
      _effectiveFocusNode.addListener(_handleFocusChanged);
      _focused = _effectiveFocusNode.hasFocus;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _effectiveFocusNode.removeListener(_handleFocusChanged);
    _internalFocusNode?.dispose();
    _lift.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    final nextHasText = widget.controller.text.isNotEmpty;
    if (nextHasText != _hasText && mounted) {
      setState(() => _hasText = nextHasText);
    }
  }

  void _handleFocusChanged() {
    if (!mounted) return;
    setState(() => _focused = _effectiveFocusNode.hasFocus);
    _driveSpring();
  }

  void _setHovered(bool value) {
    if (_hovered == value || !mounted) return;
    setState(() => _hovered = value);
    _driveSpring();
  }

  void _driveSpring() {
    final target = _active ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _lift.value = target;
      return;
    }
    _lift.animateWith(
      SpringSimulation(_spring, _lift.value, target, _lift.velocity),
    );
  }

  void _clearInput() {
    widget.controller.clear();
    widget.onChanged('');
    widget.onClear?.call();
    _effectiveFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.text,
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _effectiveFocusNode.requestFocus(),
        child: AnimatedBuilder(
          animation: _lift,
          builder: (context, child) {
            final t = _lift.value;
            final ring = t.clamp(0.0, 1.0);
            final topGlass = Colors.white.withValues(alpha: 0.84 + 0.11 * ring);
            final bottomGlass = Color.lerp(
              AppColors.lightPink,
              Colors.white,
              0.45 + 0.45 * ring,
            )!.withValues(alpha: 0.78 + 0.14 * ring);

            return Transform.translate(
              offset: Offset(0, -1.5 * ring),
              child: Transform.scale(
                scale: 1 + 0.012 * ring,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0011)
                    ..rotateX(0.08 * (1 - ring)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3B0A1E)
                              .withValues(alpha: 0.16 + 0.08 * ring),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                        if (ring > 0.01)
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.30 * ring),
                            blurRadius: 14,
                            spreadRadius: 0.5,
                          ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 50),
                          padding: EdgeInsets.fromLTRB(
                            8,
                            4,
                            _hasText ? 4 : 16,
                            4,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [topGlass, bottomGlass],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(
                                alpha: 0.76 + 0.24 * ring,
                              ),
                              width: _focused ? 1.8 : 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              Transform.rotate(
                                angle: -0.07 * t,
                                child: Transform.scale(
                                  scale: 1 + 0.12 * t,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.10 + 0.06 * ring,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.20 + 0.28 * ring,
                                        ),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                      color: _focused
                                          ? AppColors.primary
                                          : _placeholderInk,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: child!),
                              if (_hasText)
                                Semantics(
                                  button: true,
                                  label: 'Hapus pencarian',
                                  excludeSemantics: true,
                                  child: Tooltip(
                                    message: 'Hapus pencarian',
                                    excludeFromSemantics: true,
                                    child: MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: _clearInput,
                                        child: SizedBox(
                                          width: 44,
                                          height: 44,
                                          child: Center(
                                            child: Container(
                                              width: 26,
                                              height: 26,
                                              decoration: BoxDecoration(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.14),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                size: 16,
                                                color: AppColors.darkText,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () {
                if (_hasText) {
                  _clearInput();
                } else {
                  _effectiveFocusNode.unfocus();
                }
              },
            },
            child: Semantics(
              textField: true,
              label: widget.semanticsLabel,
              child: TextField(
                controller: widget.controller,
                focusNode: _effectiveFocusNode,
                textInputAction: TextInputAction.search,
                onChanged: widget.onChanged,
                onSubmitted: (value) {
                  _effectiveFocusNode.unfocus();
                  widget.onSubmitted?.call(value);
                },
                cursorColor: AppColors.primary,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                // Overrides AppTheme's opaque fill and pink outline so the glass shell owns focus styling.
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  hintText: widget.hintText,
                  hintStyle: const TextStyle(
                    color: _placeholderInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
