import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/threshold_provider.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';
import '../widgets/shell_scope.dart';

class ThresholdScreen extends StatelessWidget {
  const ThresholdScreen({super.key});

  // Brand colors (same teal family used across the app)
  static const Color _teal = Color(0xFF2E9E9E);
  static const Color _tealDark = Color(0xFF1A6B6B);

  // Built-in presets: name, threshold (%), duration (sec)
  static const List<_Preset> _builtIn = [
    _Preset('Tomato', 45, 25),
    _Preset('Watermelon', 35, 40),
    _Preset('Cabbage', 55, 20),
  ];

  double _scale(BuildContext context) =>
      (MediaQuery.of(context).size.width / 375).clamp(0.8, 1.2);

  // ------------------------------------------------------------
  // ACTIONS
  // ------------------------------------------------------------

  void _setValues(ThresholdProvider p, {int? threshold, int? duration}) {
    if (threshold != null) p.irrigationThreshold = threshold.toDouble();
    if (duration != null) p.pumpDuration = duration;
    p.syncSettingsToFirestore();
  }

  void _confirmReset(BuildContext context, ThresholdProvider p) {
    showDialog(
      context: context,
      builder:
          (ctx) => _dialog(
            title: 'Reset settings',
            content: const Text(
              'Restore the default threshold and pump duration?',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  p.resetToDefaults();
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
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

    InputDecoration deco(String label, {String? suffix}) => InputDecoration(
      labelText: label,
      suffixText: suffix,
      labelStyle: const TextStyle(color: Colors.white70),
      suffixStyle: const TextStyle(color: Colors.white70),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.greenAccent),
      ),
    );

    showDialog(
      context: context,
      builder:
          (ctx) => _dialog(
            title: 'New preset',
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    style: const TextStyle(color: Colors.white),
                    textCapitalization: TextCapitalization.words,
                    decoration: deco('Plant name'),
                  ),
                  TextField(
                    controller: threshold,
                    style: const TextStyle(color: Colors.white),
                    keyboardType: TextInputType.number,
                    decoration: deco('Moisture threshold', suffix: '%'),
                  ),
                  TextField(
                    controller: duration,
                    style: const TextStyle(color: Colors.white),
                    keyboardType: TextInputType.number,
                    decoration: deco('Pump duration', suffix: 'sec'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  final n = name.text.trim();
                  final t = int.tryParse(threshold.text.trim());
                  final d = int.tryParse(duration.text.trim());
                  if (n.isNotEmpty && t != null && d != null) {
                    p.addCustomPreset(
                      CustomPreset(
                        name: n,
                        threshold: t.clamp(0, 100),
                        duration: d.clamp(0, 180),
                      ),
                    );
                    Navigator.pop(ctx);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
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
            title: 'Delete preset',
            content: Text(
              'Delete "$name"? This can\'t be undone.',
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.white70),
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

  Widget _dialog({
    required String title,
    required Widget content,
    required List<Widget> actions,
  }) {
    return AlertDialog(
      backgroundColor: const Color(0xFF123F42),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.teal.withValues(alpha: 0.4)),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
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
    final scale = _scale(context);

    final body = SafeArea(
      top: false,
      child: Consumer<ThresholdProvider>(
        builder: (ctx, p, _) {
          final threshold = p.irrigationThreshold.round();
          final duration = p.pumpDuration;

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(
              left: 16 * scale,
              right: 16 * scale,
              top: 8 * scale,
              // extra room so fields stay visible above the keyboard
              bottom: 8 * scale + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              children: [
                SizedBox(height: 8 * scale),
                _buildSummaryCard(
                  scale: scale,
                  threshold: threshold,
                  duration: duration,
                  onReset: () => _confirmReset(ctx, p),
                ),
                SizedBox(height: 16 * scale),
                _buildSettingsCard(ctx, p, scale),
                SizedBox(height: 16 * scale),
                _buildPresetsCard(ctx, p, scale, threshold, duration),
                SizedBox(height: 24 * scale),
              ],
            ),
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
  // SUMMARY CARD
  // ------------------------------------------------------------

  Widget _buildSummaryCard({
    required double scale,
    required int threshold,
    required int duration,
    required VoidCallback onReset,
  }) {
    return _glassCard(
      scale: scale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Irrigation Settings',
                  style: TextStyle(
                    fontSize: 20 * scale,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              IconButton(
                onPressed: onReset,
                tooltip: 'Reset to defaults',
                icon: const Icon(
                  Icons.restart_alt_rounded,
                  color: Colors.greenAccent,
                ),
                iconSize: 26 * scale,
                splashRadius: 22 * scale,
              ),
            ],
          ),
          SizedBox(height: 4 * scale),
          Text(
            'The pump starts when soil moisture drops below your threshold.',
            style: TextStyle(fontSize: 12 * scale, color: Colors.white70),
          ),
          SizedBox(height: 16 * scale),
          Row(
            children: [
              Expanded(
                child: _statTile(
                  scale: scale,
                  icon: Icons.water_drop_outlined,
                  value: '$threshold%',
                  label: 'Moisture threshold',
                ),
              ),
              SizedBox(width: 12 * scale),
              Expanded(
                child: _statTile(
                  scale: scale,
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

  Widget _statTile({
    required double scale,
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      padding: EdgeInsets.all(12 * scale),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16 * scale),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.greenAccent, size: 24 * scale),
          SizedBox(width: 10 * scale),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 18 * scale,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5 * scale,
                    color: Colors.white70,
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
  // SETTINGS CARD (sliders + steppers + number box)
  // ------------------------------------------------------------

  Widget _buildSettingsCard(
    BuildContext context,
    ThresholdProvider p,
    double scale,
  ) {
    return _glassCard(
      scale: scale,
      child: Column(
        children: [
          _settingControl(
            context: context,
            scale: scale,
            icon: Icons.opacity,
            title: 'Moisture threshold',
            subtitle: 'Irrigate when moisture falls below this level',
            value: p.irrigationThreshold,
            min: 0,
            max: 100,
            unit: '%',
            onChanged: (v) => p.irrigationThreshold = v,
            onChangeEnd: (_) => p.syncSettingsToFirestore(),
            onTyped: (v) => p.irrigationThreshold = v.toDouble(),
            onCommit: p.syncSettingsToFirestore,
            onStep:
                (delta) => _setValues(
                  p,
                  threshold: (p.irrigationThreshold.round() + delta).clamp(
                    0,
                    100,
                  ),
                ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 16 * scale),
            child: Divider(color: Colors.white.withValues(alpha: 0.12)),
          ),
          _settingControl(
            context: context,
            scale: scale,
            icon: Icons.timelapse,
            title: 'Pump duration',
            subtitle: 'How long the pump runs each cycle',
            value: p.pumpDuration.toDouble(),
            min: 0,
            max: 180,
            unit: ' sec',
            onChanged: (v) => p.pumpDuration = v.toInt(),
            onChangeEnd: (_) => p.syncSettingsToFirestore(),
            onTyped: (v) => p.pumpDuration = v,
            onCommit: p.syncSettingsToFirestore,
            onStep:
                (delta) => _setValues(
                  p,
                  duration: (p.pumpDuration + delta).clamp(0, 180),
                ),
          ),
        ],
      ),
    );
  }

  Widget _settingControl({
    required BuildContext context,
    required double scale,
    required IconData icon,
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required String unit,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
    required ValueChanged<int> onTyped,
    required VoidCallback onCommit,
    required void Function(int delta) onStep,
  }) {
    final stepW = 32 * scale;
    final gap = 8 * scale;
    final fieldW = 76 * scale;

    void step(int delta) {
      FocusManager.instance.primaryFocus?.unfocus();
      onStep(delta);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: EdgeInsets.all(8 * scale),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.greenAccent, size: 20 * scale),
            ),
            SizedBox(width: 12 * scale),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16 * scale,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11 * scale,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 10 * scale),
        Row(
          children: [
            _stepButton(scale, Icons.remove, () => step(-1)),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: Colors.orange.shade400,
                  inactiveTrackColor: Colors.white30,
                  thumbColor: Colors.white,
                  overlayColor: Colors.white24,
                  valueIndicatorColor: Colors.orange.shade400,
                  valueIndicatorTextStyle: TextStyle(
                    color: Colors.white,
                    fontSize: 12 * scale,
                  ),
                  trackHeight: 6.0 * scale,
                ),
                child: Slider(
                  value: value.clamp(min, max),
                  min: min,
                  max: max,
                  divisions: (max - min).round(),
                  label: '${value.round()}$unit',
                  onChangeStart:
                      (_) => FocusManager.instance.primaryFocus?.unfocus(),
                  onChanged: onChanged,
                  onChangeEnd: onChangeEnd,
                ),
              ),
            ),
            _stepButton(scale, Icons.add, () => step(1)),
            SizedBox(width: gap),
            SizedBox(
              width: fieldW,
              child: _ValueField(
                value: value.round(),
                min: min.round(),
                max: max.round(),
                unit: unit.trim(),
                scale: scale,
                onChanged: onTyped,
                onCommit: onCommit,
              ),
            ),
          ],
        ),
        // min / max labels aligned under the slider track
        Row(
          children: [
            SizedBox(width: stepW),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 6 * scale),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${min.round()}$unit',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 11 * scale,
                      ),
                    ),
                    Text(
                      '${max.round()}$unit',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 11 * scale,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: stepW + gap + fieldW),
          ],
        ),
      ],
    );
  }

  Widget _stepButton(double scale, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 32 * scale,
        height: 32 * scale,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.1),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Icon(icon, color: Colors.white, size: 18 * scale),
      ),
    );
  }

  // ------------------------------------------------------------
  // PRESETS CARD
  // ------------------------------------------------------------

  Widget _buildPresetsCard(
    BuildContext context,
    ThresholdProvider p,
    double scale,
    int threshold,
    int duration,
  ) {
    final custom = p.customPresets;

    return _glassCard(
      scale: scale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Plant Presets',
                  style: TextStyle(
                    fontSize: 18 * scale,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddPresetDialog(context, p),
                icon: Icon(Icons.add, size: 18 * scale),
                label: Text(
                  'Add custom',
                  style: TextStyle(fontSize: 13 * scale),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(
                    horizontal: 12 * scale,
                    vertical: 8 * scale,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20 * scale),
                  ),
                  elevation: 2,
                ),
              ),
            ],
          ),
          SizedBox(height: 4 * scale),
          Text(
            custom.isEmpty
                ? 'Tap a plant to apply its settings.'
                : 'Tap a plant to apply its settings. Press and hold a custom preset to delete it.',
            style: TextStyle(fontSize: 12 * scale, color: Colors.white70),
          ),
          SizedBox(height: 14 * scale),
          LayoutBuilder(
            builder: (context, c) {
              final gap = 12 * scale;
              final tileWidth = (c.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final preset in _builtIn)
                    SizedBox(
                      width: tileWidth,
                      child: _presetTile(
                        scale: scale,
                        name: preset.name,
                        threshold: preset.threshold,
                        duration: preset.duration,
                        selected:
                            preset.threshold == threshold &&
                            preset.duration == duration,
                        onTap:
                            () => _setValues(
                              p,
                              threshold: preset.threshold,
                              duration: preset.duration,
                            ),
                      ),
                    ),
                  for (int i = 0; i < custom.length; i++)
                    SizedBox(
                      width: tileWidth,
                      child: _presetTile(
                        scale: scale,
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
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _presetTile({
    required double scale,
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
        padding: EdgeInsets.symmetric(
          horizontal: 14 * scale,
          vertical: 12 * scale,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _teal.withValues(alpha: isCustom ? 0.7 : 0.8),
              _tealDark.withValues(alpha: isCustom ? 0.7 : 0.8),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20 * scale),
          border: Border.all(
            color:
                selected
                    ? Colors.greenAccent
                    : Colors.white.withValues(alpha: 0.3),
            width: (selected ? 1.6 : 0.8) * scale,
          ),
        ),
        child: Column(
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
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14 * scale,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle,
                    color: Colors.greenAccent,
                    size: 16 * scale,
                  ),
              ],
            ),
            SizedBox(height: 4 * scale),
            Text(
              '$threshold% moisture · $duration sec',
              style: TextStyle(color: Colors.white70, fontSize: 11 * scale),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // GLASS CARD
  // ------------------------------------------------------------

  Widget _glassCard({required Widget child, required double scale}) {
    return SizedBox(
      width: double.infinity,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.teal.withValues(alpha: 1.0),
              Colors.black.withValues(alpha: 0.5),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24 * scale),
          border: Border.all(
            color: Colors.teal.withValues(alpha: 0.3),
            width: 1 * scale,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 8 * scale,
              offset: Offset(0, 3 * scale),
            ),
          ],
        ),
        child: Padding(padding: EdgeInsets.all(16 * scale), child: child),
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

/// Compact number box that sits beside a slider and stays in sync with it.
/// Updates live while typing; clamps + saves on submit or when focus is lost.
class _ValueField extends StatefulWidget {
  final int value;
  final int min;
  final int max;
  final String unit;
  final double scale;
  final ValueChanged<int> onChanged;
  final VoidCallback onCommit;

  const _ValueField({
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.scale,
    required this.onChanged,
    required this.onCommit,
  });

  @override
  State<_ValueField> createState() => _ValueFieldState();
}

class _ValueFieldState extends State<_ValueField> {
  late final TextEditingController _controller;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.value}');
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _ValueField old) {
    super.didUpdateWidget(old);
    // Follow slider / +- / preset / reset changes while not being edited.
    if (!_focus.hasFocus && _controller.text != '${widget.value}') {
      _controller.text = '${widget.value}';
    }
  }

  void _onFocusChange() {
    if (!_focus.hasFocus) _commit();
  }

  void _commit() {
    final parsed = int.tryParse(_controller.text.trim());
    final v = (parsed ?? widget.value).clamp(widget.min, widget.max);
    _controller.text = '$v';
    widget.onChanged(v);
    widget.onCommit();
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = widget.scale;
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14 * scale),
      borderSide: BorderSide(color: c, width: w),
    );

    return TextField(
      controller: _controller,
      focusNode: _focus,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      cursorColor: Colors.greenAccent,
      style: TextStyle(
        fontSize: 15 * scale,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      ),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.2),
        suffixText: widget.unit,
        suffixStyle: TextStyle(fontSize: 11 * scale, color: Colors.white70),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 6 * scale,
          vertical: 10 * scale,
        ),
        enabledBorder: border(Colors.white.withValues(alpha: 0.12), 1),
        focusedBorder: border(Colors.greenAccent, 1.4),
      ),
      onChanged: (text) {
        final parsed = int.tryParse(text);
        if (parsed != null) {
          widget.onChanged(parsed.clamp(widget.min, widget.max));
        }
      },
      onSubmitted: (_) => _focus.unfocus(),
    );
  }
}
