import 'package:flutter/widgets.dart';

/// Placed around the swipeable pages in MainNavigationScreen.
/// Widgets that belong to the fixed "shell" (header + background) check this
/// and render nothing when they are inside a swipeable page, so the header and
/// background stay put while only the content slides.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required super.child});

  static bool isActive(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellScope>() != null;

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}
