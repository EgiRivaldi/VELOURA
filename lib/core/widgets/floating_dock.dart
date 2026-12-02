import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';

class DockItem {
  const DockItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
    this.badgeColor = AppColors.primary,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;
  final Color badgeColor;
}

/// Bottom navigation rendered as a floating dock: tilted in perspective,
/// icons lift and tilt on hover, press or keyboard focus, and the active tab
/// shows its name under the icon. Inactive names live in tooltips.
class FloatingDock extends StatelessWidget {
  const FloatingDock({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  });

  final List<DockItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  static const double _buttonSize = 44;
  static const double _labelArea = 16;
  static const double _horizontalPadding = 12;

  @override
  Widget build(BuildContext context) {
    final count = items.length;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          heightFactor: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final inner = constraints.maxWidth - _horizontalPadding * 2;
              final itemWidth = (inner / count).clamp(_buttonSize, 60.0);

              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(0.14),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    _horizontalPadding,
                    8,
                    _horizontalPadding,
                    6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.secondary.withValues(alpha: 0.35),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: SizedBox(
                    width: itemWidth * count,
                    height: _buttonSize + _labelArea,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < count; i++)
                          SizedBox(
                            width: itemWidth,
                            child: Column(
                              children: [
                                SizedBox(
                                  height: _buttonSize,
                                  child: _DockButton(
                                    item: items[i],
                                    active: i == currentIndex,
                                    onTap: () => onSelected(i),
                                  ),
                                ),
                                SizedBox(
                                  height: _labelArea,
                                  child: _ActiveLabel(
                                    text: items[i].label,
                                    visible: i == currentIndex,
                                    animate: !reduceMotion,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ActiveLabel extends StatelessWidget {
  const _ActiveLabel({
    required this.text,
    required this.visible,
    required this.animate,
  });

  final String text;
  final bool visible;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final duration = animate
        ? const Duration(milliseconds: 220)
        : Duration.zero;
    return ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        curve: Curves.easeOut,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, -0.4),
          duration: duration,
          curve: Curves.easeOutBack,
          child: OverflowBox(
            maxWidth: 84,
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: AppColors.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatefulWidget {
  const _DockButton({
    required this.item,
    required this.active,
    required this.onTap,
  });

  final DockItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton>
    with SingleTickerProviderStateMixin {
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 20,
  );

  late final AnimationController _lift = AnimationController.unbounded(
    vsync: this,
  );

  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _raised => _hovered || _pressed || _focused;

  @override
  void dispose() {
    _lift.dispose();
    super.dispose();
  }

  void _setState({bool? hovered, bool? pressed, bool? focused}) {
    _hovered = hovered ?? _hovered;
    _pressed = pressed ?? _pressed;
    _focused = focused ?? _focused;

    final target = _raised ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _lift.value = target;
      return;
    }
    _lift.animateWith(
      SpringSimulation(_spring, _lift.value, target, _lift.velocity),
    );
  }

  Widget _icon(Color color) {
    final item = widget.item;
    final glyph = Icon(
      widget.active ? item.activeIcon : item.icon,
      size: 24,
      color: color,
    );
    if (item.badgeCount <= 0) return glyph;
    return Badge.count(
      count: item.badgeCount,
      backgroundColor: item.badgeColor,
      child: glyph,
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final semanticsLabel = item.badgeCount > 0
        ? '${item.label}, ${item.badgeCount} belum dibaca'
        : item.label;
    final color = widget.active ? AppColors.primary : AppColors.darkText;

    return Semantics(
      button: true,
      selected: widget.active,
      label: semanticsLabel,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _setState(hovered: true),
        onExit: (_) => _setState(hovered: false),
        child: Actions(
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: Focus(
            onFocusChange: (focused) => _setState(focused: focused),
            child: Tooltip(
              message: item.label,
              waitDuration: const Duration(milliseconds: 100),
              preferBelow: false,
              excludeFromSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                onTapDown: (_) => _setState(pressed: true),
                onTapUp: (_) => _setState(pressed: false),
                onTapCancel: () => _setState(pressed: false),
                child: Center(
                  child: AnimatedBuilder(
                    animation: _lift,
                    builder: (context, child) {
                      final t = _lift.value;
                      final ring = t.clamp(0.0, 1.0);
                      return Transform.rotate(
                        angle: -0.0873 * t,
                        child: Transform.scale(
                          scale: 1 + 0.2 * t,
                          child: Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.primary.withValues(
                                  alpha: 0.4 * ring,
                                ),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.2 * ring,
                                  ),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: _icon(color),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
