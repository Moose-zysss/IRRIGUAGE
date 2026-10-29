import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'shell_scope.dart';

/// A quiet, stable canvas shared by all screens.
class GradientBackground extends StatelessWidget {
  const GradientBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (ShellScope.isActive(context)) return child;
    return ColoredBox(
      color: AppPalette.of(context).background,
      child: SizedBox.expand(child: child),
    );
  }
}
