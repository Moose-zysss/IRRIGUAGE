import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:irriguage/providers/connection_service.dart';

import 'connection_actions.dart';
import 'connection_screen.dart';
import 'shell_scope.dart';

class AppHeader extends StatelessWidget {
  final String title;

  const AppHeader({super.key, this.title = 'Irrigauge'});

  @override
  Widget build(BuildContext context) {
    // Inside the swipeable pages the shell already shows one fixed header.
    if (ShellScope.isActive(context)) return const SizedBox.shrink();

    final statusBarHeight = MediaQuery.of(context).padding.top;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: statusBarHeight + 12,
        bottom: 16,
        left: 20,
        right: 20,
      ),
      decoration: BoxDecoration(
        color: AppPalette.of(context).background,
        border: Border(
          bottom: BorderSide(color: AppPalette.of(context).border),
        ),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/logo.png',
            width: 36,
            height: 36,
            fit: BoxFit.contain,
            errorBuilder:
                (_, __, ___) => Icon(
                  Icons.water_drop,
                  color: AppPalette.of(context).ink,
                  size: 32,
                ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: AppPalette.of(context).ink,
                letterSpacing: 0.5,
              ),
            ),
          ),
          _ConnectionStatusButton(),
        ],
      ),
    );
  }
}

class _ConnectionStatusButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ConnectionService(),
      builder: (context, _) {
        final isConnected = ConnectionService().isConnected;
        return GestureDetector(
          onTap: () {
            if (isConnected) {
              ConnectionActions.confirmDisconnect(context);
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ConnectionScreen()),
              );
            }
          },
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppPalette.of(context).accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppPalette.of(context).border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isConnected ? Icons.check_circle : Icons.settings_ethernet,
                  color: AppPalette.of(context).ink,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  isConnected ? 'Connected' : 'Connect',
                  style: TextStyle(
                    color: AppPalette.of(context).ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
