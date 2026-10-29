import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../widgets/app_header.dart';
import '../widgets/connection_status_overlay.dart';
import '../widgets/gradient_background.dart';
import '../widgets/shell_scope.dart';
import 'dashboard_screens.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'threshold_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final User user;

  const MainNavigationScreen({super.key, required this.user});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;
  late final List<Widget> _screens;
  final PageController _pageController = PageController();
  bool _isAnimating = false; // ignore onPageChanged while a tap-animation runs

  @override
  void initState() {
    super.initState();
    _screens = [
      DashboardScreen(user: widget.user),
      const ThresholdScreen(),
      const HistoryScreen(),
      SettingsScreen(user: widget.user),
    ];
    // No need to call startRecording – SensorProvider already adds records to HistoryProvider
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onTap(int index) {
    if (_selectedIndex == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedIndex = index);
    _isAnimating = true;
    _pageController
        .animateToPage(
          index,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        )
        .whenComplete(() => _isAnimating = false);
  }

  void _onPageChanged(int index) {
    if (_isAnimating || _selectedIndex == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    // Fixed background + fixed header; only the page contents slide.
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: false,
        resizeToAvoidBottomInset: false,
        // keep the nav bar under the keyboard
        body: Column(
          children: [
            const AppHeader(),
            Expanded(
              child: ShellScope(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true, // header already handles the status bar
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: _onPageChanged,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      for (final screen in _screens) _KeepAlive(child: screen),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        // The connection status strip sits directly ABOVE the nav bar.
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ConnectionStatusBar(),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppPalette.of(context).border),
                ),
              ),
              child: NavigationBar(
                selectedIndex: _selectedIndex,
                onDestinationSelected: _onTap,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.space_dashboard_outlined),
                    selectedIcon: Icon(Icons.space_dashboard_rounded),
                    label: 'Dashboard',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.tune_outlined),
                    label: 'Threshold',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.history_rounded),
                    label: 'History',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings_rounded),
                    label: 'Settings',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps each tab's state alive while it is swiped off-screen.
class _KeepAlive extends StatefulWidget {
  final Widget child;

  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
