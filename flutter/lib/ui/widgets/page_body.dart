import 'package:material_ui/material_ui.dart';

/// Horizontal page padding that follows RESPONSIVE_UI_SPEC.md section 1.4:
/// 16 dp on phones, 24 dp on tablets/narrow windows, 32 dp on desktop.
double pageHorizontalPadding(double width) {
  if (width < 600) return 16;
  if (width < 1200) return 24;
  return 32;
}

/// Vertically scrollable page content with a responsive padding and the 1280 dp content cap.
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.child,
    this.maxWidth = 1280,
    this.padding,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hPad = padding != null
            ? null
            : EdgeInsets.symmetric(
                horizontal: pageHorizontalPadding(constraints.maxWidth),
              );
        return SingleChildScrollView(
          padding:
              padding ?? hPad!.add(const EdgeInsets.symmetric(vertical: 20)),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        );
      },
    );
  }
}

/// Non-scrolling page body for screens that manage their own scrolling, with the same gutters.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child, this.maxWidth = 1280});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hPad = pageHorizontalPadding(constraints.maxWidth);
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
