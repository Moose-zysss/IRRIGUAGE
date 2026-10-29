import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import 'gradient_background.dart';

/// Shared building blocks so every secondary screen looks and behaves the same
/// (Nielsen #4 – consistency and standards).
class AppUi {
  AppUi._();

  /// Text-field look used inside dialogs and forms.
  static InputDecoration inputDecoration(
    BuildContext context,
    String label, {
    Widget? suffixIcon,
  }) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: AppPalette.of(context).muted),
      floatingLabelStyle: TextStyle(color: AppPalette.of(context).accent),
      filled: true,
      fillColor: AppPalette.of(context).surface,
      suffixIcon: suffixIcon,
      border: border(AppPalette.of(context).muted, 1),
      enabledBorder: border(AppPalette.of(context).muted, 1),
      focusedBorder: border(AppPalette.of(context).accent, 1.4),
      counterStyle: TextStyle(color: AppPalette.of(context).muted),
    );
  }
}

/// Shared surface for grouped content.
class AppGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AppGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: AppPalette.of(context).panel,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Small caps label that names a group of settings (visual hierarchy).
class AppSectionLabel extends StatelessWidget {
  final String text;

  const AppSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: AppPalette.of(context).muted,
        ),
      ),
    );
  }
}

class AppDivider extends StatelessWidget {
  const AppDivider({super.key});

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: AppPalette.of(context).ink.withValues(alpha: 0.12),
  );
}

class AppIconBubble extends StatelessWidget {
  final IconData icon;
  final Color? color;

  const AppIconBubble({super.key, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppPalette.of(context).surface,
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        color: color ?? AppPalette.of(context).accent,
        size: 20,
      ),
    );
  }
}

/// Standard row: icon + title + optional description + optional trailing.
/// A chevron appears automatically when the row is tappable (recognition).
class AppTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;

  const AppTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailing,
    this.onTap,
    this.chevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final showChevron = chevron && onTap != null && trailing == null;
    // Material(transparency) so the ripple draws ABOVE the card's gradient.
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              AppIconBubble(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.of(context).ink,
                      ),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppPalette.of(context).muted,
                            height: 1.3,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailingText != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    trailingText!,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppPalette.of(context).muted,
                    ),
                  ),
                ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: trailing,
                ),
              if (showChevron)
                Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.chevron_right,
                    color: AppPalette.of(context).muted,
                    size: 22,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label / value line used for device details.
class AppInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const AppInfoRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 13, color: AppPalette.of(context).muted),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppPalette.of(context).ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Themed switch that matches the app palette.
class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const AppSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: onChanged,
      activeTrackColor: AppPalette.of(context).accent,
      inactiveTrackColor: AppPalette.of(context).surface,
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected)
                ? AppPalette.of(context).onAccent
                : AppPalette.of(context).muted,
      ),
      trackOutlineColor: WidgetStateProperty.all(AppPalette.of(context).muted),
    );
  }
}

/// Dialogs in the app theme.
class AppDialog {
  AppDialog._();

  static ShapeBorder shape(BuildContext context) => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(24),
    side: BorderSide(color: AppPalette.of(context).border),
  );

  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: AppPalette.of(context).surface,
            shape: shape(context),
            title: Text(
              title,
              style: TextStyle(
                color: AppPalette.of(context).ink,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              message,
              style: TextStyle(color: AppPalette.of(context).muted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: AppPalette.of(context).muted),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      destructive
                          ? Theme.of(context).colorScheme.error
                          : AppPalette.of(context).accent,
                  foregroundColor: AppPalette.of(context).onAccent,
                  shape: const StadiumBorder(),
                ),
                child: Text(confirmLabel),
              ),
            ],
          ),
    );
    return result ?? false;
  }

  static Future<void> info(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: AppPalette.of(context).surface,
            shape: shape(context),
            title: Text(
              title,
              style: TextStyle(
                color: AppPalette.of(context).ink,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              message,
              style: TextStyle(color: AppPalette.of(context).muted),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.of(context).accent,
                  foregroundColor: AppPalette.of(context).onAccent,
                  shape: const StadiumBorder(),
                ),
                child: const Text('Close'),
              ),
            ],
          ),
    );
  }
}

/// Scaffold for pushed (secondary) screens: same quiet header style as the
/// main app, plus a clear Back button (Nielsen #3 – user control and freedom).
class SubPageScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? bottom;
  final Widget child;

  const SubPageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;

    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                8,
                top + 8,
                16,
                bottom == null ? 16 : 12,
              ),
              decoration: BoxDecoration(
                color: AppPalette.of(context).background,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.maybePop(context),
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppPalette.of(context).ink,
                          size: 20,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppPalette.of(context).ink,
                                letterSpacing: 0.3,
                              ),
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppPalette.of(context).muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (bottom != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 12, 0, 0),
                      child: bottom,
                    ),
                ],
              ),
            ),
            Expanded(child: SafeArea(top: false, child: child)),
          ],
        ),
      ),
    );
  }
}
