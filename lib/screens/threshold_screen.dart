import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/threshold_provider.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';

class ThresholdScreen extends StatefulWidget {
  const ThresholdScreen({super.key});

  @override
  State<ThresholdScreen> createState() =>
      _ThresholdScreenState();
}

class _ThresholdScreenState extends State<ThresholdScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _resetController;

  @override
  void initState() {
    super.initState();

    _resetController =
        AnimationController(
          vsync: this,
          duration:
          const Duration(milliseconds: 150),
        );
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  // ============================================================
  // RESPONSIVE SCALE
  // ============================================================

  double _scale(BuildContext context) {
    final width =
        MediaQuery
            .of(context)
            .size
            .width;

    return (width / 375).clamp(
      0.8,
      1.2,
    );
  }

  // ============================================================
  // RESET
  // ============================================================

  void _handleReset(ThresholdProvider provider,) {
    _resetController
        .forward(from: 0.0)
        .then((_) {
      provider.resetToDefaults();
    });
  }

  // ============================================================
  // APPLY PRESET
  // ============================================================

  void _applyPreset(ThresholdProvider provider,
      int threshold,
      int duration,) {
    provider.irrigationThreshold =
        threshold.toDouble();

    provider.pumpDuration =
        duration;

    // Sync both settings to:
    // threshold/{deviceId}
    provider.syncSettingsToFirestore();
  }

  // ============================================================
  // ADD CUSTOM PRESET
  // ============================================================

  void _showAddCustomPresetDialog(BuildContext context,
      ThresholdProvider provider,) {
    final nameController =
    TextEditingController();

    final thresholdController =
    TextEditingController();

    final durationController =
    TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title:
          const Text('Add Custom Preset'),
          content:
          SingleChildScrollView(
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                TextField(
                  controller:
                  nameController,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Plant Name',
                  ),
                ),

                TextField(
                  controller:
                  thresholdController,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Threshold (%)',
                  ),
                  keyboardType:
                  TextInputType.number,
                ),

                TextField(
                  controller:
                  durationController,
                  decoration:
                  const InputDecoration(
                    labelText:
                    'Duration (sec)',
                  ),
                  keyboardType:
                  TextInputType.number,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(ctx),
              child:
              const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final name =
                nameController.text
                    .trim();

                final threshold =
                int.tryParse(
                  thresholdController
                      .text
                      .trim(),
                );

                final duration =
                int.tryParse(
                  durationController
                      .text
                      .trim(),
                );

                if (name.isNotEmpty &&
                    threshold != null &&
                    duration != null) {
                  provider.addCustomPreset(
                    CustomPreset(
                      name: name,
                      threshold:
                      threshold.clamp(
                        0,
                        100,
                      ),
                      duration:
                      duration.clamp(
                        0,
                        180,
                      ),
                    ),
                  );

                  Navigator.pop(ctx);
                }
              },
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                const Color(
                  0xFF2E9E9E,
                ),
              ),
              child:
              const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // DELETE CUSTOM PRESET
  // ============================================================

  void _showDeleteCustomPresetDialog(BuildContext context,
      ThresholdProvider provider,
      int index,) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title:
          const Text('Delete Preset'),
          content: const Text(
            'Delete this custom preset?',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(ctx),
              child:
              const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                provider
                    .removeCustomPreset(
                  index,
                );

                Navigator.pop(ctx);
              },
              style:
              TextButton.styleFrom(
                foregroundColor:
                Colors.red,
              ),
              child:
              const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final scale =
    _scale(context);

    return GradientBackground(
      child: Column(
        children: [
          const AppHeader(),

          Expanded(
            child: SafeArea(
              top: false,
              child:
              SingleChildScrollView(
                physics:
                const BouncingScrollPhysics(),

                padding:
                EdgeInsets.symmetric(
                  horizontal:
                  16 * scale,
                  vertical:
                  8 * scale,
                ),

                child: Column(
                  children: [
                    SizedBox(
                      height: 8 * scale,
                    ),

                    // ==================================================
                    // IRRIGATION SETTINGS CARD
                    // ==================================================

                    _buildGlassCard(
                      scale: scale,
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          // ------------------------------------------------
                          // HEADER
                          // ------------------------------------------------

                          Row(
                            mainAxisAlignment:
                            MainAxisAlignment
                                .spaceBetween,
                            children: [
                              Text(
                                'Irrigation Settings',
                                style:
                                TextStyle(
                                  fontSize:
                                  20 *
                                      scale,
                                  fontWeight:
                                  FontWeight
                                      .bold,
                                  color:
                                  Colors
                                      .white,
                                ),
                              ),

                              Consumer<
                                  ThresholdProvider>(
                                builder:
                                    (ctx,
                                    threshold,
                                    _,) =>
                                    ScaleTransition(
                                      scale:
                                      Tween(
                                        begin:
                                        1.0,
                                        end:
                                        0.85,
                                      ).animate(
                                        CurvedAnimation(
                                          parent:
                                          _resetController,
                                          curve:
                                          Curves
                                              .easeInOut,
                                        ),
                                      ),
                                      child:
                                      IconButton(
                                        onPressed:
                                            () =>
                                            _handleReset(
                                              threshold,
                                            ),
                                        icon:
                                        const Icon(
                                          Icons
                                              .restore,
                                          color:
                                          Colors
                                              .greenAccent,
                                        ),
                                        iconSize:
                                        28 *
                                            scale,
                                        splashRadius:
                                        24 *
                                            scale,
                                        tooltip:
                                        'Reset to defaults',
                                      ),
                                    ),
                              ),
                            ],
                          ),

                          SizedBox(
                            height:
                            16 * scale,
                          ),

                          // ==================================================
                          // AUTO / MANUAL SWITCH
                          // ==================================================

                          Consumer<
                              ThresholdProvider>(
                            builder:
                                (context,
                                provider,
                                _,) {
                              return Container(
                                width:
                                double
                                    .infinity,
                                padding:
                                EdgeInsets
                                    .symmetric(
                                  horizontal:
                                  14 *
                                      scale,
                                  vertical:
                                  12 *
                                      scale,
                                ),
                                decoration:
                                BoxDecoration(
                                  color: Colors
                                      .black
                                      .withValues(
                                    alpha:
                                    0.20,
                                  ),
                                  borderRadius:
                                  BorderRadius
                                      .circular(
                                    16 *
                                        scale,
                                  ),
                                  border:
                                  Border.all(
                                    color: Colors
                                        .white
                                        .withValues(
                                      alpha:
                                      0.12,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      provider
                                          .isAutoMode
                                          ? Icons
                                          .autorenew
                                          : Icons
                                          .pan_tool_alt,
                                      color:
                                      provider
                                          .isAutoMode
                                          ? Colors
                                          .greenAccent
                                          : Colors
                                          .orangeAccent,
                                      size:
                                      26 *
                                          scale,
                                    ),

                                    SizedBox(
                                      width:
                                      12 *
                                          scale,
                                    ),

                                    Expanded(
                                      child:
                                      Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                        children: [
                                          Text(
                                            provider
                                                .isAutoMode
                                                ? 'Automatic Mode'
                                                : 'Manual Mode',
                                            style:
                                            TextStyle(
                                              fontSize:
                                              16 *
                                                  scale,
                                              fontWeight:
                                              FontWeight
                                                  .bold,
                                              color:
                                              Colors
                                                  .white,
                                            ),
                                          ),
                                          SizedBox(
                                            height:
                                            3 *
                                                scale,
                                          ),
                                          Text(
                                            provider
                                                .isAutoMode
                                                ? 'Irrigation follows the configured threshold.'
                                                : 'Automatic irrigation is disabled.',
                                            style:
                                            TextStyle(
                                              fontSize:
                                              11 *
                                                  scale,
                                              color:
                                              Colors
                                                  .white70,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    Switch.adaptive(
                                      value: provider
                                          .isAutoMode,
                                      onChanged:
                                          (value) {
                                        provider
                                            .setIrrigationMode(
                                          value
                                              ? 'auto'
                                              : 'manual',
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),

                          SizedBox(
                            height:
                            24 * scale,
                          ),

                          // ==================================================
                          // SLIDERS
                          // ==================================================

                          Consumer<
                              ThresholdProvider>(
                            builder:
                                (ctx,
                                threshold,
                                _,) =>
                                Column(
                                  children: [
                                    // ------------------------------------------
                                    // THRESHOLD
                                    // ------------------------------------------

                                    _buildSlider(
                                      context:
                                      ctx,
                                      scale:
                                      scale,
                                      title:
                                      'Irrigation Threshold',
                                      subtitle:
                                      'Moisture percentage used for automatic irrigation',
                                      value:
                                      threshold
                                          .irrigationThreshold,
                                      min:
                                      0,
                                      max:
                                      100,
                                      unit:
                                      '%',
                                      onChanged:
                                          (value) {
                                        threshold
                                            .irrigationThreshold =
                                            value;
                                      },
                                      onChangeEnd:
                                          (_) {
                                        threshold
                                            .syncSettingsToFirestore();
                                      },
                                    ),

                                    SizedBox(
                                      height:
                                      28 *
                                          scale,
                                    ),

                                    // ------------------------------------------
                                    // DURATION
                                    // ------------------------------------------

                                    _buildSlider(
                                      context:
                                      ctx,
                                      scale:
                                      scale,
                                      title:
                                      'Pump Run Duration',
                                      subtitle:
                                      'How long the pump should run',
                                      value:
                                      threshold
                                          .pumpDuration
                                          .toDouble(),
                                      min:
                                      0,
                                      max:
                                      180,
                                      unit:
                                      ' sec',
                                      onChanged:
                                          (value) {
                                        threshold
                                            .pumpDuration =
                                            value
                                                .toInt();
                                      },
                                      onChangeEnd:
                                          (_) {
                                        threshold
                                            .syncSettingsToFirestore();
                                      },
                                    ),
                                  ],
                                ),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(
                      height:
                      20 * scale,
                    ),

                    // ==================================================
                    // PLANT PRESETS
                    // ==================================================

                    _buildGlassCard(
                      scale: scale,
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Row(
                            mainAxisAlignment:
                            MainAxisAlignment
                                .spaceBetween,
                            children: [
                              Text(
                                'Plant Presets',
                                style:
                                TextStyle(
                                  fontSize:
                                  18 *
                                      scale,
                                  fontWeight:
                                  FontWeight
                                      .w600,
                                  color:
                                  Colors
                                      .white,
                                ),
                              ),

                              Consumer<
                                  ThresholdProvider>(
                                builder:
                                    (ctx,
                                    provider,
                                    _,) =>
                                    ElevatedButton
                                        .icon(
                                      onPressed:
                                          () =>
                                          _showAddCustomPresetDialog(
                                            ctx,
                                            provider,
                                          ),
                                      icon:
                                      Icon(
                                        Icons.add,
                                        size:
                                        18 *
                                            scale,
                                      ),
                                      label:
                                      Text(
                                        'Add Custom',
                                        style:
                                        TextStyle(
                                          fontSize:
                                          13 *
                                              scale,
                                        ),
                                      ),
                                      style:
                                      ElevatedButton
                                          .styleFrom(
                                        backgroundColor:
                                        const Color(
                                          0xFF2E9E9E,
                                        ),
                                        foregroundColor:
                                        Colors
                                            .white,
                                        padding:
                                        EdgeInsets
                                            .symmetric(
                                          horizontal:
                                          12 *
                                              scale,
                                          vertical:
                                          8 *
                                              scale,
                                        ),
                                        shape:
                                        RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius
                                              .circular(
                                            20 *
                                                scale,
                                          ),
                                        ),
                                        elevation:
                                        2,
                                      ),
                                    ),
                              ),
                            ],
                          ),

                          SizedBox(
                            height:
                            12 * scale,
                          ),

                          Consumer<
                              ThresholdProvider>(
                            builder:
                                (ctx,
                                threshold,
                                _,) =>
                                Wrap(
                                  spacing:
                                  12 * scale,
                                  runSpacing:
                                  12 * scale,
                                  children: [
                                    _buildPresetChip(
                                      label:
                                      'Tomato',
                                      scale:
                                      scale,
                                      onTap:
                                          () =>
                                          _applyPreset(
                                            threshold,
                                            45,
                                            25,
                                          ),
                                    ),

                                    _buildPresetChip(
                                      label:
                                      'Watermelon',
                                      scale:
                                      scale,
                                      onTap:
                                          () =>
                                          _applyPreset(
                                            threshold,
                                            35,
                                            40,
                                          ),
                                    ),

                                    _buildPresetChip(
                                      label:
                                      'Cabbage',
                                      scale:
                                      scale,
                                      onTap:
                                          () =>
                                          _applyPreset(
                                            threshold,
                                            55,
                                            20,
                                          ),
                                    ),

                                    ...threshold
                                        .customPresets
                                        .asMap()
                                        .entries
                                        .map(
                                          (entry,) {
                                        final idx =
                                            entry
                                                .key;

                                        final preset =
                                            entry
                                                .value;

                                        return _buildPresetChip(
                                          label:
                                          preset.name,
                                          scale:
                                          scale,
                                          onTap:
                                              () =>
                                              _applyPreset(
                                                threshold,
                                                preset
                                                    .threshold,
                                                preset
                                                    .duration,
                                              ),
                                          onLongPress:
                                              () =>
                                              _showDeleteCustomPresetDialog(
                                                context,
                                                threshold,
                                                idx,
                                              ),
                                          isCustom:
                                          true,
                                        );
                                      },
                                    ),
                                  ],
                                ),
                          ),

                          SizedBox(
                            height:
                            8 * scale,
                          ),
                        ],
                      ),
                    ),

                    SizedBox(
                      height:
                      20 * scale,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // GLASS CARD
  // ============================================================

  Widget _buildGlassCard({
    required Widget child,
    required double scale,
  }) {
    return SizedBox(
      width:
      double.infinity,
      child: Container(
        decoration:
        BoxDecoration(
          gradient:
          LinearGradient(
            colors: [
              Colors.teal
                  .withValues(
                alpha: 1.0,
              ),
              Colors.black
                  .withValues(
                alpha: 0.5,
              ),
            ],
            begin:
            Alignment.topLeft,
            end:
            Alignment.bottomRight,
          ),
          borderRadius:
          BorderRadius.circular(
            24 * scale,
          ),
          border:
          Border.all(
            color: Colors.teal
                .withValues(
              alpha: 0.3,
            ),
            width:
            1 * scale,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black
                  .withValues(
                alpha: 0.1,
              ),
              blurRadius:
              8 * scale,
              offset:
              Offset(
                0,
                3 * scale,
              ),
            ),
          ],
        ),
        child:
        Padding(
          padding:
          EdgeInsets.all(
            16 * scale,
          ),
          child:
          child,
        ),
      ),
    );
  }

  // ============================================================
  // PRESET CHIP
  // ============================================================

  Widget _buildPresetChip({
    required String label,
    required double scale,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    bool isCustom = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      onLongPress:
      onLongPress,
      child: Container(
        padding:
        EdgeInsets.symmetric(
          horizontal:
          14 * scale,
          vertical:
          8 * scale,
        ),
        decoration:
        BoxDecoration(
          gradient:
          LinearGradient(
            colors: isCustom
                ? [
              Colors.teal
                  .withValues(
                alpha: 0.7,
              ),
              const Color(
                0xFF1E6A6F,
              ).withValues(
                alpha: 0.7,
              ),
            ]
                : [
              const Color(
                0xFF2E9E9E,
              ).withValues(
                alpha: 0.8,
              ),
              const Color(
                0xFF1A6B6B,
              ).withValues(
                alpha: 0.8,
              ),
            ],
            begin:
            Alignment.topLeft,
            end:
            Alignment.bottomRight,
          ),
          borderRadius:
          BorderRadius.circular(
            40 * scale,
          ),
          border:
          Border.all(
            color: Colors.white
                .withValues(
              alpha: 0.3,
            ),
            width:
            0.8 * scale,
          ),
        ),
        child:
        Text(
          label,
          style:
          TextStyle(
            color:
            Colors.white,
            fontWeight:
            FontWeight.w500,
            fontSize:
            13 * scale,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // SLIDER
  // ============================================================

  Widget _buildSlider({
    required BuildContext context,
    required double scale,
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required String unit,
    required ValueChanged<double>
    onChanged,
    ValueChanged<double>?
    onChangeEnd,
  }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style:
          TextStyle(
            fontSize:
            18 * scale,
            fontWeight:
            FontWeight.w600,
            color:
            Colors.white,
          ),
        ),

        SizedBox(
          height:
          4 * scale,
        ),

        Text(
          subtitle,
          style:
          TextStyle(
            fontSize:
            12 * scale,
            color:
            Colors.white70,
          ),
        ),

        SizedBox(
          height:
          10 * scale,
        ),

        SliderTheme(
          data:
          SliderTheme.of(
            context,
          ).copyWith(
            activeTrackColor:
            Colors.orange
                .shade400,
            inactiveTrackColor:
            Colors.white30,
            thumbColor:
            Colors.white,
            overlayColor:
            Colors.white24,
            valueIndicatorColor:
            Colors.orange
                .shade400,
            valueIndicatorTextStyle:
            TextStyle(
              color:
              Colors.white,
              fontSize:
              12 * scale,
            ),
            trackHeight:
            6.0 * scale,
          ),
          child:
          Slider(
            value:
            value.clamp(
              min,
              max,
            ),
            min:
            min,
            max:
            max,
            divisions:
            ((max - min) / 1)
                .round(),
            label:
            '${value.round()}$unit',
            onChanged:
            onChanged,
            onChangeEnd:
            onChangeEnd,
          ),
        ),

        Row(
          mainAxisAlignment:
          MainAxisAlignment
              .spaceBetween,
          children: [
            Text(
              '${min.round()}$unit',
              style:
              TextStyle(
                color:
                Colors.white70,
                fontSize:
                12 * scale,
              ),
            ),

            Text(
              '${value.round()}$unit',
              style:
              TextStyle(
                fontWeight:
                FontWeight.bold,
                color:
                Colors.white,
                fontSize:
                13 * scale,
              ),
            ),

            Text(
              '${max.round()}$unit',
              style:
              TextStyle(
                color:
                Colors.white70,
                fontSize:
                12 * scale,
              ),
            ),
          ],
        ),
      ],
    );
  }
}