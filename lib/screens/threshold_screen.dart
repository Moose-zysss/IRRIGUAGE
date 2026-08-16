import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/threshold_provider.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';

class ThresholdScreen extends StatefulWidget {
  const ThresholdScreen({super.key});

  @override
  State<ThresholdScreen> createState() => _ThresholdScreenState();
}

class _ThresholdScreenState extends State<ThresholdScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _resetController;

  @override
  void initState() {
    super.initState();
    _resetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _handleReset(ThresholdProvider provider) {
    _resetController.forward(from: 0.0).then((_) {
      provider.resetToDefaults();
    });
  }

  void _applyPreset(ThresholdProvider provider, int threshold, int duration) {
    provider.irrigationThreshold = threshold.toDouble();
    provider.pumpDuration = duration;
  }

  void _showAddCustomPresetDialog(
    BuildContext context,
    ThresholdProvider provider,
  ) {
    final nameController = TextEditingController();
    final thresholdController = TextEditingController();
    final durationController = TextEditingController();

    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Add Custom Preset'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Plant Name'),
                  ),
                  TextField(
                    controller: thresholdController,
                    decoration: const InputDecoration(
                      labelText: 'Threshold (%)',
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  TextField(
                    controller: durationController,
                    decoration: const InputDecoration(
                      labelText: 'Duration (sec)',
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  final name = nameController.text.trim();
                  final threshold = int.tryParse(
                    thresholdController.text.trim(),
                  );
                  final duration = int.tryParse(durationController.text.trim());
                  if (name.isNotEmpty &&
                      threshold != null &&
                      duration != null) {
                    provider.addCustomPreset(
                      CustomPreset(
                        name: name,
                        threshold: threshold.clamp(0, 100),
                        duration: duration.clamp(0, 180),
                      ),
                    );
                    Navigator.pop(ctx);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E9E9E),
                ),
                child: const Text('Save'),
              ),
            ],
          ),
    );
  }

  void _showDeleteCustomPresetDialog(
    BuildContext context,
    ThresholdProvider provider,
    int index,
  ) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Delete Preset'),
            content: const Text('Delete this custom preset?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  provider.removeCustomPreset(index);
                  Navigator.pop(ctx);
                },
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Column(
        children: [
          const AppHeader(),
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    // Main settings card
                    _buildGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Threshold Adjustment',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Consumer<ThresholdProvider>(
                                builder:
                                    (ctx, threshold, _) => ScaleTransition(
                                      scale: Tween(
                                        begin: 1.0,
                                        end: 0.85,
                                      ).animate(
                                        CurvedAnimation(
                                          parent: _resetController,
                                          curve: Curves.easeInOut,
                                        ),
                                      ),
                                      child: IconButton(
                                        onPressed:
                                            () => _handleReset(threshold),
                                        icon: const Icon(
                                          Icons.restore,
                                          color: Colors.greenAccent,
                                        ),
                                        iconSize: 28,
                                        splashRadius: 24,
                                        tooltip: 'Reset to defaults',
                                      ),
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Consumer<ThresholdProvider>(
                            builder:
                                (ctx, threshold, _) => Column(
                                  children: [
                                    _buildSlider(
                                      context: ctx,
                                      title: 'Irrigation Threshold',
                                      subtitle:
                                          'Pump activates below this moisture %',
                                      value:
                                          threshold.irrigationThreshold
                                              .toDouble(),
                                      min: 0,
                                      max: 100,
                                      unit: '%',
                                      onChanged:
                                          (val) =>
                                              threshold.irrigationThreshold =
                                                  val,
                                    ),
                                    const SizedBox(height: 28),
                                    _buildSlider(
                                      context: ctx,
                                      title: 'Pump Run Duration',
                                      subtitle: 'How long pump stays ON',
                                      value: threshold.pumpDuration.toDouble(),
                                      min: 0,
                                      max: 180,
                                      unit: ' sec',
                                      onChanged:
                                          (val) =>
                                              threshold.pumpDuration =
                                                  val.toInt(),
                                    ),
                                  ],
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Plant Presets card
                    _buildGlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Plant Presets',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Tap to apply – long‑press custom to delete',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Consumer<ThresholdProvider>(
                            builder:
                                (ctx, threshold, _) => Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    _buildPresetChip(
                                      label: 'Tomato',
                                      onTap:
                                          () => _applyPreset(threshold, 45, 25),
                                    ),
                                    _buildPresetChip(
                                      label: 'Watermelon',
                                      onTap:
                                          () => _applyPreset(threshold, 35, 40),
                                    ),
                                    _buildPresetChip(
                                      label: 'Cabbage',
                                      onTap:
                                          () => _applyPreset(threshold, 55, 20),
                                    ),
                                    ...threshold.customPresets
                                        .asMap()
                                        .entries
                                        .map((entry) {
                                          final idx = entry.key;
                                          final preset = entry.value;
                                          return _buildPresetChip(
                                            label: preset.name,
                                            onTap:
                                                () => _applyPreset(
                                                  threshold,
                                                  preset.threshold,
                                                  preset.duration,
                                                ),
                                            onLongPress:
                                                () =>
                                                    _showDeleteCustomPresetDialog(
                                                      context,
                                                      threshold,
                                                      idx,
                                                    ),
                                            isCustom: true,
                                          );
                                        }),
                                    _buildAddCustomChip(
                                      onTap:
                                          () => _showAddCustomPresetDialog(
                                            context,
                                            threshold,
                                          ),
                                    ),
                                  ],
                                ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Glass card with moisture‑gauge gradient (teal → black)
  Widget _buildGlassCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.teal.withValues(alpha: 1.0),
            Colors.black.withValues(alpha: 0.5),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }

  Widget _buildPresetChip({
    required String label,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    bool isCustom = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors:
                isCustom
                    ? [
                      Colors.teal.withValues(alpha: 0.7),
                      const Color(0xFF1E6A6F).withValues(alpha: 0.7),
                    ]
                    : [
                      const Color(0xFF2E9E9E).withValues(alpha: 0.8),
                      const Color(0xFF1A6B6B).withValues(alpha: 0.8),
                    ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.3),
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildAddCustomChip({required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.3),
            width: 0.8,
          ),
        ),
        child: const Text(
          '+ Add custom',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildSlider({
    required BuildContext context,
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required String unit,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: Colors.white70),
        ),
        const SizedBox(height: 10),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: Colors.green.shade400,
            // greener slider
            inactiveTrackColor: Colors.white30,
            thumbColor: Colors.white,
            overlayColor: Colors.white24,
            valueIndicatorColor: Colors.green.shade400,
            valueIndicatorTextStyle: const TextStyle(color: Colors.white),
            trackHeight: 6.0,
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: ((max - min) / 1).round(),
            label: '${value.round()}$unit',
            onChanged: onChanged,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${min.round()}$unit',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            Text(
              '${value.round()}$unit',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 13,
              ),
            ),
            Text(
              '${max.round()}$unit',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }
}
