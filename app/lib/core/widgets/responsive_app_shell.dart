import 'package:flutter/material.dart';
import 'dribbble_widgets.dart';

/// Full-bleed shell wrapping every route with the signature subtle dot-grid canvas.
class ResponsiveAppShell extends StatelessWidget {
  const ResponsiveAppShell({
    super.key,
    required this.child,
    this.maxWidth = double.infinity,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return DotGridBackground(
      child: maxWidth.isFinite
          ? Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: SizedBox.expand(child: child),
              ),
            )
          : SizedBox.expand(child: child),
    );
  }
}
