import 'dart:async';

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/app_messages.dart';
import '../config/pump_limits.dart';
import '../providers/threshold_provider.dart';
import '../services/ble_protocol.dart';
import '../widgets/app_header.dart';
import '../widgets/app_notice.dart';
import '../widgets/gradient_background.dart';
import '../widgets/shell_scope.dart';

/// Irrigation settings screen.
///
/// Layout (top → bottom), all sized at a fixed 1.0 scale and wrapped in a
/// [FittedBox] (same strategy as the dashboard) so EVERYTHING always fits
/// above the navigation bar without scrolling:
///
///   Status banner ............. only when there is something to report
///   Current configuration ..... active preset, reset, current values
///   Irrigation parameters ..... two slim inline rows (threshold, duration)
///   Plant presets ............. built-in tiles + "My presets" row
///
/// While the keyboard is open the page switches to a scroll view so the text
/// fields stay usable instead of the whole page shrinking.
class ThresholdScreen extends StatelessWidget {
  const ThresholdScreen({super.key});

  // Brand colors (same teal family used across the app)

  // Built-in presets: name, threshold (%), duration (sec)
  static const List<_Preset> _builtIn = [
    _Preset('Tomato', 45, 25),
    _Preset('Eggplant', 35, 40),
    _Preset('Cabbage', 55, 20),
  ];

  static const int _thresholdMin = 0;
  static const int _thresholdMax = 100;

  static const double _tileHeight = 48;

  // ------------------------------------------------------------
  // ACTIONS
  // ------------------------------------------------------------

  void _setValues(ThresholdProvider p, {int? threshold, int? duration}) {
    if (threshold != null) p.irrigationThreshold = threshold.toDouble();
    if (duration != null) p.pumpDuration = duration;
    p.syncSettingsToFirestore();
  }

  /// Name of the preset whose values match the current settings, if any.
  String? _activePresetName(ThresholdProvider p, int threshold, int duration) {
    for (final preset in _builtIn) {
      if (preset.threshold == threshold && preset.duration == duration) {
        return preset.name;
      }
    }
    for (final preset in p.customPresets) {
      if (preset.threshold == threshold && preset.duration == duration) {
        return preset.name;
      }
    }
    return null;
  }

  void _confirmReset(BuildContext context, ThresholdProvider p) {
    showDialog(
      context: context,
      builder:
          (ctx) => _dialog(
            context,
            title: 'Reset settings',
            content: Text(
              'Restore the default threshold and pump duration?',
              style: TextStyle(color: AppPalette.of(context).muted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: AppPalette.of(context).muted),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  p.resetToDefaults();
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.of(context).accent,
                  foregroundColor: AppPalette.of(context).onAccent,
                ),
                child: const Text('Reset'),
              ),
            ],
          ),
    );
  }

  void _showAddPresetDialog(BuildContext context, ThresholdProvider p) {
    final name = TextEditingController();
    final threshold = TextEditingController();
    final duration = TextEditingController();
    final error = ValueNotifier<String?>(null);

    InputDecoration deco(String label, {String? suffix}) => InputDecoration(
      labelText: label,
      suffixText: suffix,
      labelStyle: TextStyle(color: AppPalette.of(context).muted),
      suffixStyle: TextStyle(color: AppPalette.of(context).muted),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(
          color: AppPalette.of(context).ink.withValues(alpha: 0.3),
        ),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: AppPalette.of(context).accent),
      ),
    );

    showDialog(
      context: context,
      builder:
          (ctx) => _dialog(
            context,
            title: 'New preset',
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    style: TextStyle(color: AppPalette.of(context).ink),
                    textCapitalization: TextCapitalization.words,
                    decoration: deco('Plant name'),
                  ),
                  TextField(
                    controller: threshold,
                    style: TextStyle(color: AppPalette.of(context).ink),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: deco('Moisture threshold', suffix: '%'),
                  ),
                  TextField(
                    controller: duration,
                    style: TextStyle(color: AppPalette.of(context).ink),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: deco('Pump duration', suffix: 'sec'),
                  ),
                  ValueListenableBuilder<String?>(
                    valueListenable: error,
                    builder:
                        (_, msg, __) =>
                            msg == null
                                ? const SizedBox.shrink()
                                : Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    msg,
                                    style: const TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: AppPalette.of(context).muted),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  final n = name.text.trim();
                  final t = int.tryParse(threshold.text.trim());
                  final d = int.tryParse(duration.text.trim());
                  if (n.isEmpty) {
                    error.value = 'Enter a plant name.';
                    return;
                  }
                  if (t == null || t < _thresholdMin || t > _thresholdMax) {
                    error.value = 'Moisture threshold must be 0–100%.';
                    return;
                  }
                  if (d == null || d < PumpLimits.min || d > PumpLimits.max) {
                    error.value =
                        'Pump duration must be ${PumpLimits.min}–${PumpLimits.max} sec.';
                    return;
                  }
                  p.addCustomPreset(
                    CustomPreset(name: n, threshold: t, duration: d),
                  );
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.of(context).accent,
                  foregroundColor: AppPalette.of(context).onAccent,
                ),
                child: const Text('Save preset'),
              ),
            ],
          ),
    );
  }

  void _showDeletePresetDialog(
    BuildContext context,
    ThresholdProvider p,
    int index,
    String name,
  ) {
    showDialog(
      context: context,
      builder:
          (ctx) => _dialog(
            context,
            title: 'Delete preset',
            content: Text(
              'Delete "$name"? This can\'t be undone.',
              style: TextStyle(color: AppPalette.of(context).muted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: AppPalette.of(context).muted),
                ),
              ),
              TextButton(
                onPressed: () {
                  p.removeCustomPreset(index);
                  Navigator.pop(ctx);
                },
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
  }

  Widget _dialog(
    BuildContext context, {
    required String title,
    required Widget content,
    required List<Widget> actions,
  }) {
    return AlertDialog(
      backgroundColor: AppPalette.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppPalette.of(context).border),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: AppPalette.of(context).ink,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: content,
      actions: actions,
    );
  }

  // ------------------------------------------------------------
  // BUILD
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      top: false,
      child: Consumer<ThresholdProvider>(
        builder: (ctx, p, _) {
          final threshold = p.irrigationThreshold.round();
          final duration = p.pumpDuration;
          final activePreset = _activePresetName(p, threshold, duration);
          final banner = _bannerInfo(p);
          final keyboard = MediaQuery.of(ctx).viewInsets.bottom;

          return LayoutBuilder(
            builder: (ctx, c) {
              final contentWidth = c.maxWidth - 32;

              Widget content(double width) => SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (banner != null) _buildStatusBanner(context, banner),

                    _sectionTitle(context, 'Current configuration'),
                    const SizedBox(height: 8),
                    _buildSummaryCard(
                      context,
                      threshold: threshold,
                      duration: duration,
                      activePreset: activePreset,
                      onReset: () => _confirmReset(ctx, p),
                    ),
                    const SizedBox(height: 14),

                    _sectionTitle(context, 'Irrigation parameters'),
                    const SizedBox(height: 8),
                    _buildParametersCard(context, p),
                    const SizedBox(height: 14),

                    _sectionTitle(
                      context,
                      'Plant presets',
                      trailing: _addPresetButton(ctx, p),
                    ),
                    const SizedBox(height: 8),
                    _buildPresetsCard(ctx, p, threshold, duration),
                  ],
                ),
              );

              // Keyboard open: scroll so the text fields stay reachable.
              if (keyboard > 0) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 8 + keyboard),
                  child: content(contentWidth),
                );
              }

              // Normal: scale the whole page down if it is taller than the
              // space available, so all content always fits.
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topCenter,
                  child: content(contentWidth),
                ),
              );
            },
          );
        },
      ),
    );

    // Inside MainNavigationScreen the header + background are fixed and shared.
    if (ShellScope.isActive(context)) return body;

    return GradientBackground(
      child: Column(children: [const AppHeader(), Expanded(child: body)]),
    );
  }

  // ------------------------------------------------------------
  // SHARED HELPERS
  // ------------------------------------------------------------

  /// Section title, same style as the dashboard (icon + bold title).
  Widget _sectionTitle(BuildContext context, String title, {Widget? trailing}) {
    return SizedBox(
      height: 28,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppPalette.of(context).ink,
                letterSpacing: 0.3,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  /// Small uppercase label for a group inside a card.
  Widget _groupLabel(
    BuildContext context, {
    required String label,
    String? badge,
    String? hint,
  }) {
    return SizedBox(
      height: 16,
      child: Row(
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: AppPalette.of(context).muted,
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: AppPalette.of(context).surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  fontSize: 9.5,
                  color: AppPalette.of(context).muted,
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: Divider(
              color: AppPalette.of(context).ink.withValues(alpha: 0.12),
              height: 1,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Text(
              hint,
              style: TextStyle(
                fontSize: 9.5,
                color: AppPalette.of(context).muted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // STATUS BANNER (not connected / Bluetooth command progress / errors)
  // ------------------------------------------------------------

  _BannerInfo? _bannerInfo(ThresholdProvider p) {
    final result = p.lastCommandResult;

    if (!p.hasDevice) {
      return _BannerInfo(
        message: AppMessages.settingsNotSent,
        kind: NoticeKind.warning,
        icon: AppNotice.iconOf(NoticeKind.warning),
      );
    }
    if (p.lastBleError != null) {
      return _BannerInfo(
        message: p.lastBleError!,
        kind: NoticeKind.error,
        icon: AppNotice.iconOf(NoticeKind.error),
      );
    }
    if (p.usingBluetooth && result != null) {
      if (result.isSuccess) {
        return _BannerInfo(
          message: result.message,
          kind: NoticeKind.success,
          icon: AppNotice.iconOf(NoticeKind.success),
        );
      }
      if (result.stage == CommandStage.failed ||
          result.stage == CommandStage.rejected) {
        return _BannerInfo(
          message: result.message,
          kind: NoticeKind.error,
          icon: AppNotice.iconOf(NoticeKind.error),
        );
      }
      // still being delivered to the pump node
      return _BannerInfo(
        message: result.message,
        kind: NoticeKind.info,
        icon: AppNotice.iconOf(NoticeKind.warning),
        busy: true,
      );
    }
    return null;
  }

  Widget _buildStatusBanner(BuildContext context, _BannerInfo info) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppBanner(
        kind: info.kind,
        message: info.message,
        icon: info.icon,
        busy: info.busy,
        scale: 1,
      ),
    );
  }

  // ------------------------------------------------------------
  // CURRENT CONFIGURATION
  // ------------------------------------------------------------

  Widget _buildSummaryCard(
    BuildContext context, {
    required int threshold,
    required int duration,
    required String? activePreset,
    required VoidCallback onReset,
  }) {
    final matches = activePreset != null;

    return _glassCard(
      context,
      padding: 10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Takes all the width the Reset button leaves, so the preset
              // name is shown in full (wraps to a 2nd line if it is long).
              Expanded(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color:
                        matches
                            ? AppPalette.of(
                              context,
                            ).accent.withValues(alpha: 0.18)
                            : AppPalette.of(context).surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color:
                          matches
                              ? AppPalette.of(context).accent
                              : AppPalette.of(
                                context,
                              ).ink.withValues(alpha: 0.3),
                      width: matches ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        matches ? Icons.check_circle : Icons.tune_rounded,
                        size: 24,
                        color:
                            matches
                                ? AppPalette.of(context).accent
                                : AppPalette.of(context).muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              matches ? 'ACTIVE PRESET' : 'CURRENT SETUP',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                                color:
                                    matches
                                        ? AppPalette.of(context).accent
                                        : AppPalette.of(context).muted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              activePreset ?? 'Custom values',
                              maxLines: 2,
                              softWrap: true,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                color: AppPalette.of(context).ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reset', style: TextStyle(fontSize: 12.5)),
                style: TextButton.styleFrom(
                  foregroundColor: AppPalette.of(context).accent,
                  minimumSize: const Size(0, 26),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _statTile(
                  context,
                  icon: Icons.water_drop_outlined,
                  value: '$threshold%',
                  label: 'Moisture threshold',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statTile(
                  context,
                  icon: Icons.timer_outlined,
                  value: '$duration sec',
                  label: 'Pump duration',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statTile(
    BuildContext context, {
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppPalette.of(context).surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppPalette.of(context).ink.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppPalette.of(context).accent, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppPalette.of(context).ink,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppPalette.of(context).muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // IRRIGATION PARAMETERS (two slim inline rows)
  // ------------------------------------------------------------

  Widget _buildParametersCard(BuildContext context, ThresholdProvider p) {
    return _glassCard(
      context,
      padding: 8,
      child: Column(
        children: [
          _parameterRow(
            context,
            icon: Icons.opacity,
            title: 'Moisture threshold',
            subtitle: 'Pump starts below · $_thresholdMin–$_thresholdMax%',
            field: _ValueStepper(
              value: p.irrigationThreshold.round(),
              min: _thresholdMin,
              max: _thresholdMax,
              unit: '%',
              onChanged: (v) => p.irrigationThreshold = v.toDouble(),
              onCommit: p.syncSettingsToFirestore,
            ),
          ),
          const SizedBox(height: 6),
          _parameterRow(
            context,
            icon: Icons.timelapse,
            title: 'Pump duration',
            subtitle: 'Per cycle · ${PumpLimits.min}–${PumpLimits.max} sec',
            field: _ValueStepper(
              value: p.pumpDuration,
              min: PumpLimits.min,
              max: PumpLimits.max,
              unit: 'sec',
              onChanged: (v) => p.pumpDuration = v,
              onCommit: p.syncSettingsToFirestore,
            ),
          ),
        ],
      ),
    );
  }

  /// One slim row: icon, title/subtitle on the left, stepper on the right.
  Widget _parameterRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget field,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppPalette.of(context).surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppPalette.of(context).ink.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppPalette.of(context).accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.of(context).ink,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppPalette.of(context).muted,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 148, child: field),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // PLANT PRESETS (Built-in → My presets)
  // ------------------------------------------------------------

  Widget _addPresetButton(BuildContext context, ThresholdProvider p) {
    return ElevatedButton.icon(
      onPressed: () => _showAddPresetDialog(context, p),
      icon: const Icon(Icons.add, size: 16),
      label: const Text('Add', style: TextStyle(fontSize: 12.5)),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppPalette.of(context).accent,
        foregroundColor: AppPalette.of(context).onAccent,
        minimumSize: const Size(0, 28),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 2,
      ),
    );
  }

  Widget _buildPresetsCard(
    BuildContext context,
    ThresholdProvider p,
    int threshold,
    int duration,
  ) {
    final custom = p.customPresets;

    return _glassCard(
      context,
      padding: 10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _groupLabel(context, label: 'Built-in', badge: '${_builtIn.length}'),
          const SizedBox(height: 6),
          Row(
            children: [
              for (int i = 0; i < _builtIn.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _presetTile(
                    context,
                    name: _builtIn[i].name,
                    threshold: _builtIn[i].threshold,
                    duration: _builtIn[i].duration,
                    selected:
                        _builtIn[i].threshold == threshold &&
                        _builtIn[i].duration == duration,
                    onTap:
                        () => _setValues(
                          p,
                          threshold: _builtIn[i].threshold,
                          duration: _builtIn[i].duration,
                        ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          _groupLabel(
            context,
            label: 'My presets',
            badge: '${custom.length}',
            hint: custom.isEmpty ? null : 'Hold to delete',
          ),
          const SizedBox(height: 6),
          // Fixed-height row: page height never depends on preset count.
          SizedBox(
            height: _tileHeight,
            child:
                custom.isEmpty
                    ? _emptyCustomState(context)
                    : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: custom.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder:
                          (_, i) => SizedBox(
                            width: 112,
                            child: _presetTile(
                              context,
                              name: custom[i].name,
                              threshold: custom[i].threshold,
                              duration: custom[i].duration,
                              isCustom: true,
                              selected:
                                  custom[i].threshold == threshold &&
                                  custom[i].duration == duration,
                              onTap:
                                  () => _setValues(
                                    p,
                                    threshold: custom[i].threshold,
                                    duration: custom[i].duration,
                                  ),
                              onLongPress:
                                  () => _showDeletePresetDialog(
                                    context,
                                    p,
                                    i,
                                    custom[i].name,
                                  ),
                            ),
                          ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCustomState(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppPalette.of(context).surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppPalette.of(context).ink.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.bookmark_add_outlined,
            color: AppPalette.of(context).muted,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No custom presets yet. Tap Add to save your own.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: AppPalette.of(context).muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _presetTile(
    BuildContext context, {
    required String name,
    required int threshold,
    required int duration,
    required bool selected,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    bool isCustom = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: _tileHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: AppPalette.of(context).surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                selected
                    ? AppPalette.of(context).accent
                    : AppPalette.of(context).ink.withValues(alpha: 0.3),
            width: selected ? 1.6 : 0.8,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppPalette.of(context).ink,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle,
                    color: AppPalette.of(context).accent,
                    size: 14,
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '$threshold% · $duration sec',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppPalette.of(context).muted,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // GLASS CARD
  // ------------------------------------------------------------

  Widget _glassCard(
    BuildContext context, {
    required Widget child,
    double padding = 16,
  }) {
    return SizedBox(
      width: double.infinity,
      child: Container(
        decoration: AppPalette.of(context).panel,
        child: Padding(padding: EdgeInsets.all(padding), child: child),
      ),
    );
  }
}

class _Preset {
  final String name;
  final int threshold;
  final int duration;

  const _Preset(this.name, this.threshold, this.duration);
}

class _BannerInfo {
  final String message;
  final NoticeKind kind;
  final IconData icon;
  final bool busy;

  const _BannerInfo({
    required this.message,
    required this.kind,
    required this.icon,
    this.busy = false,
  });
}

// ==============================================================
// VALUE STEPPER  ( −  [ 45 % ]  + )   — compact
// ==============================================================

/// Slider-free numeric input.
///
/// * Tap − / + for single steps, press and hold to repeat.
/// * Type a value directly; it applies live and is clamped on submit / blur.
/// * [onChanged] fires on every change (local state only).
/// * [onCommit] fires once when the interaction ends (release / blur), so the
///   provider syncs to Firestore without being spammed while holding +/-.
class _ValueStepper extends StatefulWidget {
  final int value;
  final int min;
  final int max;
  final String unit;
  final ValueChanged<int> onChanged;
  final VoidCallback onCommit;

  const _ValueStepper({
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
    required this.onCommit,
  });

  @override
  State<_ValueStepper> createState() => _ValueStepperState();
}

class _ValueStepperState extends State<_ValueStepper> {
  late final TextEditingController _controller;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.value}');
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _ValueStepper old) {
    super.didUpdateWidget(old);
    // Follow +/- / preset / reset changes while the field isn't being edited.
    if (!_focus.hasFocus && _controller.text != '${widget.value}') {
      _controller.text = '${widget.value}';
    }
  }

  void _onFocusChange() {
    if (!_focus.hasFocus) _commitTyped();
  }

  void _commitTyped() {
    final parsed = int.tryParse(_controller.text.trim());
    final v = (parsed ?? widget.value).clamp(widget.min, widget.max).toInt();
    _controller.text = '$v';
    widget.onChanged(v);
    widget.onCommit();
  }

  void _step(int delta) {
    FocusManager.instance.primaryFocus?.unfocus();
    final next = (widget.value + delta).clamp(widget.min, widget.max).toInt();
    if (next != widget.value) widget.onChanged(next);
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );

    return Row(
      children: [
        _RepeatStepButton(
          icon: Icons.remove,
          tooltip: 'Decrease',
          enabled: widget.value > widget.min,
          onStep: () => _step(-1),
          onRelease: widget.onCommit,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            cursorColor: AppPalette.of(context).accent,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppPalette.of(context).ink,
            ),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: AppPalette.of(context).surface,
              suffixText: widget.unit,
              suffixStyle: TextStyle(
                fontSize: 10.5,
                color: AppPalette.of(context).muted,
              ),
              contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              enabledBorder: border(
                AppPalette.of(context).ink.withValues(alpha: 0.15),
                1,
              ),
              focusedBorder: border(AppPalette.of(context).accent, 1.6),
            ),
            onChanged: (text) {
              final parsed = int.tryParse(text);
              if (parsed != null) {
                widget.onChanged(parsed.clamp(widget.min, widget.max).toInt());
              }
            },
            onSubmitted: (_) => _focus.unfocus(),
          ),
        ),
        const SizedBox(width: 6),
        _RepeatStepButton(
          icon: Icons.add,
          tooltip: 'Increase',
          enabled: widget.value < widget.max,
          onStep: () => _step(1),
          onRelease: widget.onCommit,
        ),
      ],
    );
  }
}

/// Small circular +/- button: steps once on press, then repeats while held.
class _RepeatStepButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onStep;
  final VoidCallback onRelease;

  const _RepeatStepButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onStep,
    required this.onRelease,
  });

  @override
  State<_RepeatStepButton> createState() => _RepeatStepButtonState();
}

class _RepeatStepButtonState extends State<_RepeatStepButton> {
  Timer? _delay;
  Timer? _repeat;
  bool _pressed = false;

  void _start() {
    if (!widget.enabled) return;
    setState(() => _pressed = true);
    HapticFeedback.selectionClick();
    widget.onStep();
    _delay = Timer(const Duration(milliseconds: 400), () {
      _repeat = Timer.periodic(const Duration(milliseconds: 70), (_) {
        if (!widget.enabled) {
          _stop();
          return;
        }
        widget.onStep();
      });
    });
  }

  void _stop() {
    final wasActive = _pressed;
    _delay?.cancel();
    _repeat?.cancel();
    _delay = null;
    _repeat = null;
    if (mounted && _pressed) setState(() => _pressed = false);
    if (wasActive) widget.onRelease();
  }

  @override
  void dispose() {
    _delay?.cancel();
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: Listener(
        onPointerDown: (_) => _start(),
        onPointerUp: (_) => _stop(),
        onPointerCancel: (_) => _stop(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppPalette.of(context).ink.withValues(
              alpha: !widget.enabled ? 0.04 : (_pressed ? 0.22 : 0.1),
            ),
            border: Border.all(
              color: AppPalette.of(
                context,
              ).ink.withValues(alpha: widget.enabled ? 0.3 : 0.1),
            ),
          ),
          child: Icon(
            widget.icon,
            size: 18,
            color:
                widget.enabled
                    ? AppPalette.of(context).ink
                    : AppPalette.of(context).muted,
          ),
        ),
      ),
    );
  }
}
