import 'package:flutter/material.dart';

class Bp {
  Bp._();

  static const double compact = 600;
  static const double medium = 900;
  static const double large = 1200;

  static bool isCompact(double width) => width < compact;
  static bool isExpanded(double width) => width >= medium;
  static bool isLarge(double width) => width >= large;

  static double textK(BuildContext context) {
    final k = MediaQuery.textScalerOf(context).scale(1.0);
    if (k < 1.0) return 1.0;
    if (k > 1.6) return 1.6;
    return k;
  }

  /// [maxContent] 
  static EdgeInsets pagePadding(
    BuildContext context, {
    double maxContent = 720,
    double side = 20,
    double top = 10,
    double bottom = 30,
  }) {
    final width = MediaQuery.sizeOf(context).width;
    final h = width > maxContent + side * 2 ? (width - maxContent) / 2 : side;
    return EdgeInsets.fromLTRB(h, top, h, bottom);
  }
}

/// Memusatkan [child] dengan lebar maksimal [maxWidth] (untuk body non-scroll).
class CenteredContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final AlignmentGeometry alignment;

  const CenteredContent({
    super.key,
    required this.child,
    this.maxWidth = 720,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}