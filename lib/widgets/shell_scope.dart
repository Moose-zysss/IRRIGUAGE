import 'package:flutter/widgets.dart';

/// Marks pages that share the navigation screen's header and background.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required super.child});

  static bool isActive(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellScope>() != null;

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}
