import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MoistureRecord {
  final DateTime timestamp;
  final double averageMoisture;
  final double humidity;
  final bool pumpActive;

  MoistureRecord({
    required this.timestamp,
    required this.averageMoisture,
    required this.humidity,
    required this.pumpActive,
  });

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'averageMoisture': averageMoisture,
    'humidity': humidity,
    'pumpActive': pumpActive,
  };

  factory MoistureRecord.fromJson(Map<String, dynamic> json) => MoistureRecord(
    timestamp: DateTime.parse(json['timestamp']),
    averageMoisture: json['averageMoisture'],
    humidity: json['humidity'],
    pumpActive: json['pumpActive'],
  );
}

class HistoryProvider extends ChangeNotifier {
  List<MoistureRecord> _history = [];
  static const int _maxRecords = 500; // keep last 500 records

  List<MoistureRecord> get history => List.unmodifiable(_history);

  HistoryProvider() {
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString('history');
    if (jsonString != null) {
      final List<dynamic> list = jsonDecode(jsonString);
      _history = list.map((item) => MoistureRecord.fromJson(item)).toList();
      notifyListeners();
    }
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final List<Map<String, dynamic>> jsonList =
        _history.map((record) => record.toJson()).toList();
    await prefs.setString('history', jsonEncode(jsonList));
  }

  void addRecord(MoistureRecord record) {
    _history.insert(0, record); // newest first
    if (_history.length > _maxRecords) {
      _history.removeLast();
    }
    _saveHistory();
    notifyListeners();
  }

  // Optional: clear all history (useful for testing)
  Future<void> clearHistory() async {
    _history.clear();
    await _saveHistory();
    notifyListeners();
  }
}
