import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
        extendBody: true,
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
            Container(
              margin: EdgeInsets.zero,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF2E9E9E),
                    Color(0xFF1E6A6F),
                    Color(0xFF0B3B3F),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(32),
                  topRight: Radius.circular(32),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                bottom: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 20,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildNavItem(
                        icon: Icons.speed_rounded,
                        label: 'Dashboard',
                        index: 0,
                      ),
                      _buildNavItem(
                        icon: Icons.adjust_rounded,
                        label: 'Threshold',
                        index: 1,
                      ),
                      _buildNavItem(
                        icon: Icons.history,
                        label: 'History',
                        index: 2,
                      ),
                      _buildNavItem(
                        icon: Icons.settings,
                        label: 'Settings',
                        index: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => _onTap(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 20 : 12,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          gradient:
              isSelected
                  ? const LinearGradient(
                    colors: [Color(0xFF1A6B6B), Color(0xFF0B3B3F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                  : null,
          color: isSelected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 1.0, end: isSelected ? 1.15 : 1.0),
              duration: const Duration(milliseconds: 200),
              curve: Curves.elasticOut,
              builder: (context, scale, child) {
                return Transform.scale(
                  scale: scale,
                  child: Icon(
                    icon,
                    color:
                        isSelected ? const Color(0xFF00E676) : Colors.white70,
                    size: 28,
                  ),
                );
              },
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF00E676),
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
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
