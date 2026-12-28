import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Visible keyboard focus ring used by custom interactive surfaces.
///
/// The ring is an accent outline (2.5 dp, offset 2 dp) painted outside the child, matching
/// RESPONSIVE_UI_SPEC.md section 1.7. Material buttons, fields and tabs get the same ring from
/// [buildAppTheme]; custom cards, list rows, option rows and tiles wrap themselves in this
/// widget.
class AppFocusRing extends StatelessWidget {
  const AppFocusRing({
    super.key,
    required this.focused,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.width = 2.5,
    this.offset = 2,
  });

  final bool focused;
  final Widget child;
  final BorderRadius borderRadius;
  final double width;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: focused
          ? FocusRingPainter(
              color: context.colors.focus,
              borderRadius: borderRadius,
              strokeWidth: width,
              offset: offset,
            )
          : null,
      child: child,
    );
  }
}

/// Paints a rounded focus outline outside the widget bounds.
class FocusRingPainter extends CustomPainter {
  const FocusRingPainter({
    required this.color,
    required this.borderRadius,
    this.strokeWidth = 2.5,
    this.offset = 2,
  });

  final Color color;
  final BorderRadius borderRadius;
  final double strokeWidth;
  final double offset;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      -offset,
      -offset,
      size.width + offset * 2,
      size.height + offset * 2,
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;
    canvas.drawRRect(
      borderRadius.toRRect(rect).inflate(strokeWidth / 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(FocusRingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.offset != offset;
}

/// Reusable focusable, tappable surface for custom rows, cards and tiles.
///
/// It supplies:
/// * a focus node and visible [AppFocusRing];
/// * minimum height of 48 dp (touch target);
/// * hover highlight on pointer devices;
/// * selection colours and a semantics button/selected state.
class AppFocusSurface extends StatefulWidget {
  const AppFocusSurface({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.enabled = true,
    this.color,
    this.selectedColor,
    this.borderColor,
    this.selectedBorderColor,
    this.borderWidth = 1,
    this.borderRadius = 8,
    this.padding = EdgeInsets.zero,
    this.minHeight = 48,
    this.minWidth = 0,
    this.tooltip,
    this.semanticsLabel,
    this.semanticButton = true,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool enabled;
  final Color? color;
  final Color? selectedColor;
  final Color? borderColor;
  final Color? selectedBorderColor;
  final double borderWidth;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double minHeight;
  final double minWidth;
  final String? tooltip;
  final String? semanticsLabel;
  final bool semanticButton;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<bool>? onFocusChange;

  @override
  State<AppFocusSurface> createState() => _AppFocusSurfaceState();
}

class _AppFocusSurfaceState extends State<AppFocusSurface> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(widget.borderRadius);
    final background = widget.selected
        ? (widget.selectedColor ?? colors.sel)
        : (widget.color ?? Colors.transparent);
    final border = widget.selected
        ? (widget.selectedBorderColor ?? colors.accent)
        : (widget.borderColor ?? colors.border);
    final borderWidth = widget.selected
        ? widget.borderWidth + 1
        : widget.borderWidth;
    final interactive = widget.enabled && widget.onTap != null;
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: widget.minHeight,
        minWidth: widget.minWidth,
      ),
      child: Padding(padding: widget.padding, child: widget.child),
    );
    Widget surface = AppFocusRing(
      focused: _focused && interactive,
      borderRadius: radius,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: interactive || widget.selected ? border : Colors.transparent,
            width: borderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          canRequestFocus: interactive,
          onTap: interactive ? widget.onTap : null,
          onLongPress: interactive ? widget.onLongPress : null,
          onFocusChange: (focused) {
            if (_focused == focused) return;
            setState(() => _focused = focused);
            widget.onFocusChange?.call(focused);
          },
          hoverColor: colors.hover,
          focusColor: Colors.transparent,
          splashColor: colors.sel.withValues(alpha: 0.4),
          highlightColor: Colors.transparent,
          customBorder: RoundedRectangleBorder(borderRadius: radius),
          child: content,
        ),
      ),
    );
    if (widget.tooltip != null) {
      surface = Tooltip(message: widget.tooltip!, child: surface);
    }
    return Semantics(
      container: true,
      button: widget.semanticButton && interactive,
      selected: widget.selected,
      enabled: widget.enabled,
      label: widget.semanticsLabel,
      excludeSemantics: widget.semanticsLabel != null,
      child: surface,
    );
  }
}
