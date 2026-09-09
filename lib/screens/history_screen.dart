import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/history_provider.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _listFilter = 'all'; // 'all', 'pump_on', 'pump_off'

  static const Color _moistureColor = Color(0xFF2E9E9E);
  static const Color _humidityColor = Colors.orangeAccent;

  Color _getLineColor(double value) {
    if (value < 30) return Colors.orange;
    if (value < 70) return Colors.green;
    return Colors.blue;
  }

  List<MoistureRecord> _getFilteredList(List<MoistureRecord> source) {
    var list = List<MoistureRecord>.from(source);
    if (_listFilter == 'pump_on')
      list = list.where((r) => r.pumpActive).toList();
    if (_listFilter == 'pump_off')
      list = list.where((r) => !r.pumpActive).toList();
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  List<MoistureRecord> _getFilteredChronologicalList(
    List<MoistureRecord> source,
  ) {
    var list = List<MoistureRecord>.from(source);
    if (_listFilter == 'pump_on')
      list = list.where((r) => r.pumpActive).toList();
    if (_listFilter == 'pump_off')
      list = list.where((r) => !r.pumpActive).toList();
    list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return list;
  }

  void _showNotificationsPopup(
    BuildContext context,
    List<MoistureRecord> history,
  ) {
    // Filter last 6 hours
    final now = DateTime.now();
    final sixHoursAgo = now.subtract(const Duration(hours: 6));
    final recent =
        history.where((r) => r.timestamp.isAfter(sixHoursAgo)).toList();

    // Find highest and lowest moisture in last 6 hours
    MoistureRecord? highest;
    MoistureRecord? lowest;
    for (var record in recent) {
      if (highest == null || record.averageMoisture > highest.averageMoisture)
        highest = record;
      if (lowest == null || record.averageMoisture < lowest.averageMoisture)
        lowest = record;
    }

    // Pump activations in last 6 hours
    final pumpEvents = recent.where((r) => r.pumpActive).toList();
    final pumpCount = pumpEvents.length;
    final lastPump = pumpEvents.isNotEmpty ? pumpEvents.first.timestamp : null;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder:
          (ctx) => Container(
            height: MediaQuery.of(ctx).size.height * 0.6,
            margin: const EdgeInsets.all(16),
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
              border: Border.all(
                color: Colors.teal.withValues(alpha: 0.3),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              children: [
                const SizedBox(height: 16),
                const Text(
                  'Irrigation Summary',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const Divider(
                  color: Colors.white30,
                  thickness: 1,
                  indent: 32,
                  endIndent: 32,
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Highest moisture
                        Card(
                          color: Colors.white.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ListTile(
                            leading: const Icon(
                              Icons.arrow_upward,
                              color: Colors.greenAccent,
                            ),
                            title: const Text(
                              'Highest Moisture',
                              style: TextStyle(color: Colors.white70),
                            ),
                            subtitle:
                                highest != null
                                    ? Text(
                                      '${highest.averageMoisture.toStringAsFixed(1)}% at ${DateFormat('h:mm a').format(highest.timestamp)}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    )
                                    : const Text(
                                      'No data',
                                      style: TextStyle(color: Colors.white),
                                    ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Lowest moisture
                        Card(
                          color: Colors.white.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ListTile(
                            leading: const Icon(
                              Icons.arrow_downward,
                              color: Colors.redAccent,
                            ),
                            title: const Text(
                              'Lowest Moisture',
                              style: TextStyle(color: Colors.white70),
                            ),
                            subtitle:
                                lowest != null
                                    ? Text(
                                      '${lowest.averageMoisture.toStringAsFixed(1)}% at ${DateFormat('h:mm a').format(lowest.timestamp)}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    )
                                    : const Text(
                                      'No data',
                                      style: TextStyle(color: Colors.white),
                                    ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Pump activity summary
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pump Activity',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                pumpCount == 0
                                    ? 'The pump has not been active in the last 6 hours.'
                                    : 'The pump was active $pumpCount time${pumpCount > 1 ? 's' : ''} in the last 6 hours.',
                                style: const TextStyle(color: Colors.white70),
                              ),
                              if (lastPump != null)
                                Text(
                                  'Last activation: ${DateFormat('MMM dd, h:mm a').format(lastPump)}',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        // List of recent pump activations (optional)
                        const Text(
                          'Recent Pump Activations',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 8),
                        pumpEvents.isEmpty
                            ? const Center(
                              child: Text(
                                'None',
                                style: TextStyle(color: Colors.white54),
                              ),
                            )
                            : ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount:
                                  pumpEvents.length > 10
                                      ? 10
                                      : pumpEvents.length,
                              separatorBuilder:
                                  (_, __) =>
                                      const Divider(color: Colors.white24),
                              itemBuilder: (_, idx) {
                                final event = pumpEvents[idx];
                                return ListTile(
                                  leading: const Icon(
                                    Icons.power_settings_new,
                                    color: Colors.greenAccent,
                                    size: 18,
                                  ),
                                  title: Text(
                                    DateFormat(
                                      'MMM dd, h:mm:ss a',
                                    ).format(event.timestamp),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                    ),
                                  ),
                                  trailing: Text(
                                    '${event.averageMoisture.toStringAsFixed(0)}%',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                    ),
                                  ),
                                );
                              },
                            ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E9E9E),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: const Text(
                    'Close',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Column(
        children: [
          const AppHeader(),
          const SizedBox(height: 10),
          Expanded(
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  _buildChartCard(),
                  const SizedBox(height: 16),
                  Expanded(child: _buildListCard()),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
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
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Moisture & Humidity Trend',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Consumer<HistoryProvider>(
                  builder:
                      (ctx, provider, _) => IconButton(
                        icon: const Icon(
                          Icons.notifications,
                          color: Colors.white70,
                        ),
                        onPressed:
                            () => _showNotificationsPopup(
                              context,
                              provider.history,
                            ),
                        tooltip: 'View irrigation summary',
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              children: [
                _buildLegendItem(_moistureColor, 'Moisture'),
                _buildLegendItem(_humidityColor, 'Humidity'),
              ],
            ),
            const SizedBox(height: 12),
            Consumer<HistoryProvider>(
              builder: (ctx, provider, _) {
                final allRecords = provider.history;
                if (allRecords.isEmpty) {
                  return const SizedBox(
                    height: 230,
                    child: Center(
                      child: Text(
                        'No data',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  );
                }
                final filteredChrono = _getFilteredChronologicalList(
                  allRecords,
                );
                final recentPoints =
                    filteredChrono.length > 50
                        ? filteredChrono.sublist(filteredChrono.length - 50)
                        : filteredChrono;
                return SizedBox(
                  key: ValueKey(_listFilter),
                  height: 230,
                  child: _buildMultiLineChart(recentPoints),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildListCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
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
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Event History',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.filter_list, color: Colors.white70),
                  onSelected: (value) => setState(() => _listFilter = value),
                  itemBuilder:
                      (_) => [
                        const PopupMenuItem(
                          value: 'all',
                          child: Text(
                            'All',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'pump_on',
                          child: Text(
                            'ON',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'pump_off',
                          child: Text(
                            'OFF',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                  color: const Color(0xFF1E6A6F),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Consumer<HistoryProvider>(
              builder: (ctx, provider, _) {
                final records = _getFilteredList(provider.history);
                if (records.isEmpty) {
                  return const Center(
                    child: Text(
                      'No matching records',
                      style: TextStyle(color: Colors.white70),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  itemCount: records.length,
                  itemBuilder: (ctx, idx) => _buildHistoryCard(records[idx]),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(MoistureRecord record) {
    final statusColor = _getLineColor(record.averageMoisture);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 32,
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('MMM dd, h:mm:ss a').format(record.timestamp),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 12,
                  children: [
                    _buildInfoChip(
                      Icons.water_drop,
                      '${record.averageMoisture.toStringAsFixed(0)}%',
                      Colors.cyan,
                    ),
                    _buildInfoChip(
                      Icons.thermostat,
                      '${record.humidity.toStringAsFixed(0)}%',
                      Colors.orangeAccent,
                    ),
                    _buildInfoChip(
                      Icons.opacity,
                      record.pumpActive ? 'ON' : 'OFF',
                      record.pumpActive ? Colors.greenAccent : Colors.white54,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: color),
        const SizedBox(width: 2),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildMultiLineChart(List<MoistureRecord> records) {
    final moistureSpots = List.generate(
      records.length,
      (i) => FlSpot(i.toDouble(), records[i].averageMoisture),
    );
    final humiditySpots = List.generate(
      records.length,
      (i) => FlSpot(i.toDouble(), records[i].humidity),
    );

    // We want exactly 5 label positions: start, 25%, 50%, 75%, end
    const int numLabels = 5;
    final List<int> labelIndices = [];
    if (records.isEmpty) {
      labelIndices.add(0);
    } else if (records.length <= numLabels) {
      // Show all indices if fewer points
      labelIndices.addAll(Iterable.generate(records.length, (i) => i));
    } else {
      for (int i = 0; i < numLabels; i++) {
        final fraction = i / (numLabels - 1); // 0, 0.25, 0.5, 0.75, 1.0
        final index = (fraction * (records.length - 1)).round();
        labelIndices.add(index);
      }
    }

    return RepaintBoundary(
      key: ValueKey('chart_${records.length}_$_listFilter'),
      child: ClipRect(
        clipBehavior: Clip.antiAlias,
        child: LineChart(
          LineChartData(
            clipData: FlClipData.all(),
            gridData: FlGridData(
              show: true,
              getDrawingHorizontalLine:
                  (v) => FlLine(
                    color: Colors.white.withValues(alpha: 0.15),
                    strokeWidth: 0.5,
                  ),
              getDrawingVerticalLine:
                  (v) => FlLine(
                    color: Colors.white.withValues(alpha: 0.15),
                    strokeWidth: 0.5,
                  ),
            ),
            titlesData: FlTitlesData(
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 42,
                  getTitlesWidget: (value, meta) {
                    final idx = value.toInt();
                    // Show label only if idx is in the fixed labelIndices list
                    if (labelIndices.contains(idx) &&
                        idx >= 0 &&
                        idx < records.length) {
                      return Transform.rotate(
                        angle: -0.4,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8, right: 4),
                          child: Text(
                            DateFormat('h:mm a').format(records[idx].timestamp),
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      );
                    }
                    return const Text('');
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 25,
                  getTitlesWidget:
                      (value, meta) => Text(
                        '${value.toInt()}%',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                        ),
                      ),
                  reservedSize: 30,
                ),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: moistureSpots,
                isCurved: true,
                barWidth: 2.5,
                color: _moistureColor,
                belowBarData: BarAreaData(
                  show: true,
                  color: _moistureColor.withValues(alpha: 0.2),
                ),
                dotData: const FlDotData(show: false),
              ),
              LineChartBarData(
                spots: humiditySpots,
                isCurved: true,
                barWidth: 2.5,
                color: _humidityColor,
                belowBarData: BarAreaData(show: false),
                dotData: const FlDotData(show: false),
              ),
            ],
            minY: 0,
            maxY: 100,
            lineTouchData: LineTouchData(
              enabled: true,
              touchSpotThreshold: 20.0,
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (spot) => Colors.white.withValues(alpha: 0.9),
                getTooltipItems: (touchedSpots) {
                  if (touchedSpots.isEmpty) return [];
                  final index = touchedSpots.first.x.toInt();
                  if (index < 0 || index >= records.length) return [];
                  final record = records[index];
                  final tooltipText =
                      'Moisture: ${record.averageMoisture.toStringAsFixed(1)}%\nHumidity: ${record.humidity.toStringAsFixed(1)}%';
                  return [
                    LineTooltipItem(
                      tooltipText,
                      const TextStyle(
                        color: Color(0xFF1A3A3A),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ];
                },
                fitInsideHorizontally: true,
                fitInsideVertically: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
