import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CustomPreset {
  final String name;
  final int threshold; // irrigation threshold (%)
  final int duration; // pump duration (seconds)

  CustomPreset({
    required this.name,
    required this.threshold,
    required this.duration,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'threshold': threshold,
    'duration': duration,
  };

  factory CustomPreset.fromJson(Map<String, dynamic> json) => CustomPreset(
    name: json['name'],
    threshold: json['threshold'],
    duration: json['duration'],
  );
}

class ThresholdProvider extends ChangeNotifier {
  static const String _irrigationKey = 'irrigation_threshold';
  static const String _pumpDurationKey = 'pump_duration_seconds';
  static const String _customPresetsKey = 'custom_presets';

  final SharedPreferences _prefs;
  double _irrigationThreshold = 45.0;
  int _pumpDuration = 30;
  List<CustomPreset> _customPresets = [];

  ThresholdProvider(this._prefs) {
    _loadThresholds();
    _loadCustomPresets();
  }

  void _loadThresholds() {
    _irrigationThreshold = _prefs.getDouble(_irrigationKey) ?? 45.0;
    _pumpDuration = _prefs.getInt(_pumpDurationKey) ?? 30;
    if (_pumpDuration < 0) _pumpDuration = 0;
    if (_pumpDuration > 180) _pumpDuration = 180;
    notifyListeners();
  }

  void _loadCustomPresets() {
    final String? stored = _prefs.getString(_customPresetsKey);
    if (stored != null) {
      try {
        final List<dynamic> list = jsonDecode(stored);
        _customPresets = list.map((e) => CustomPreset.fromJson(e)).toList();
      } catch (_) {
        _customPresets = [];
      }
    } else {
      _customPresets = [];
    }
    notifyListeners();
  }

  void _saveCustomPresets() {
    final String json = jsonEncode(
      _customPresets.map((e) => e.toJson()).toList(),
    );
    _prefs.setString(_customPresetsKey, json);
  }

  double get irrigationThreshold => _irrigationThreshold;

  int get pumpDuration => _pumpDuration;

  set irrigationThreshold(double value) {
    if (_irrigationThreshold != value) {
      _irrigationThreshold = value;
      _prefs.setDouble(_irrigationKey, value);
      notifyListeners();
    }
  }

  set pumpDuration(int value) {
    final clamped = value.clamp(0, 180);
    if (_pumpDuration != clamped) {
      _pumpDuration = clamped;
      _prefs.setInt(_pumpDurationKey, clamped);
      notifyListeners();
    }
  }

  void resetToDefaults() {
    irrigationThreshold = 45.0;
    pumpDuration = 30;
  }

  List<CustomPreset> get customPresets => List.unmodifiable(_customPresets);

  void addCustomPreset(CustomPreset preset) {
    _customPresets.add(preset);
    _saveCustomPresets();
    notifyListeners();
  }

  void removeCustomPreset(int index) {
    if (index >= 0 && index < _customPresets.length) {
      _customPresets.removeAt(index);
      _saveCustomPresets();
      notifyListeners();
    }
  }
}
