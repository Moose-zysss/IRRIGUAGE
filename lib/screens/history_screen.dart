import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/history_provider.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';

enum _PumpFilter { all, on, off }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _PumpFilter _filter = _PumpFilter.all;

  static const Color _moistureColor = Color(0xFF7FE3D6);
  static const Color _humidityColor = Color(0xFFFF9800);
  static const Color _pumpColor = Color(0xFF5CC8FF);

  // Same thresholds as before: below 30 dry, 30-70 optimal, 70 and above wet.
  static const double _dryBelow = 30;
  static const double _wetFrom = 70;

  // ------------------------------------------------------------ helpers
  ({String label, Color color}) _status(double moisture) {
    if (moisture < _dryBelow) return (label: 'Dry', color: Colors.orange);
    if (moisture < _wetFrom)
      return (label: 'Optimal', color: Colors.greenAccent);
    return (label: 'Wet', color: Colors.lightBlueAccent);
  }

  String _ago(Duration d) {
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) {
      final m = d.inMinutes % 60;
      return m == 0 ? '${d.inHours} h ago' : '${d.inHours} h $m min ago';
    }
    return '${d.inDays} day${d.inDays > 1 ? 's' : ''} ago';
  }

  String _duration(Duration d) {
    if (d.inMinutes < 60) return '${d.inMinutes} min';
    final m = d.inMinutes % 60;
    return m == 0 ? '${d.inHours} h' : '${d.inHours} h $m min';
  }

  String _dayLabel(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('EEEE, MMM d').format(t);
  }

  String _windowLabel(MoistureRecord r) {
    final s = r.windowStart, e = r.timestamp;
    final sameHalf = (s.hour ~/ 12) == (e.hour ~/ 12);
    final start = DateFormat(sameHalf ? 'h:mm' : 'h:mm a').format(s);
    return '$start – ${DateFormat('h:mm a').format(e)}';
  }

  BoxDecoration _panel() => BoxDecoration(
    gradient: LinearGradient(
      colors: [Colors.teal, Colors.black.withValues(alpha: 0.5)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: Colors.teal.withValues(alpha: 0.3), width: 1),
    boxShadow: const [
      BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
    ],
  );

  // -------------------------------------------------------------- build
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
              child: Consumer<HistoryProvider>(
                builder:
                    (ctx, p, _) => RefreshIndicator(
                      onRefresh: p.refresh,
                      child: _buildBody(ctx, p),
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, HistoryProvider p) {
    final records = p.last24h; // chronological
    final now = DateTime.now();

    // Moisture change versus the previous reading (only if no window was missed).
    final deltas = <String, double>{};
    for (var i = 1; i < records.length; i++) {
      final gap = records[i].timestamp.difference(records[i - 1].timestamp);
      if (gap <= HistoryProvider.maxGap) {
        deltas[records[i].id] =
            records[i].averageMoisture - records[i - 1].averageMoisture;
      }
    }

    final shown =
        records.reversed.where((r) {
          switch (_filter) {
            case _PumpFilter.on:
              return r.pumpActive;
            case _PumpFilter.off:
              return !r.pumpActive;
            case _PumpFilter.all:
              return true;
          }
        }).toList();

    // Flatten into day headers (DateTime) and records.
    final items = <Object>[];
    String? lastDay;
    for (final r in shown) {
      final label = _dayLabel(r.timestamp);
      if (label != lastDay) {
        items.add(label);
        lastDay = label;
      }
      items.add(r);
    }

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _buildNowCard(context, p, now),
              const SizedBox(height: 16),
              _buildChartCard(p, records, now),
              const SizedBox(height: 20),
              _buildListHeader(shown.length, records.length),
              const SizedBox(height: 4),
            ]),
          ),
        ),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  p.loading
                      ? 'Loading readings…'
                      : records.isEmpty
                      ? 'No readings in the last 24 hours. A new average is saved every 10 minutes while the gateway is online.'
                      : 'No readings match this filter.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((ctx, i) {
                final item = items[i];
                if (item is String) return _buildDayHeader(item);
                final r = item as MoistureRecord;
                return _buildRow(r, deltas[r.id]);
              }, childCount: items.length),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }

  // ----------------------------------------------------------- now card
  Widget _buildNowCard(BuildContext context, HistoryProvider p, DateTime now) {
    final latest = p.latest;

    Widget content;
    if (latest == null) {
      content = Text(
        p.error != null
            ? 'Couldn\'t load history. Pull down to try again.'
            : p.loading
            ? 'Loading the latest reading…'
            : 'No readings yet. The first average appears 10 minutes after the gateway comes online.',
        style: const TextStyle(color: Colors.white70),
      );
    } else {
      final status = _status(latest.averageMoisture);
      final age = now.difference(latest.timestamp);
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Soil moisture',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '${latest.averageMoisture.round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 44,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: status.color.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            status.label,
                            style: TextStyle(
                              color: status.color,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Humidity',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  Text(
                    latest.humidity == null
                        ? '—'
                        : '${latest.humidity!.round()}%',
                    style: const TextStyle(
                      color: _humidityColor,
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '10-minute average ending ${DateFormat('h:mm a').format(latest.timestamp)}, ${_ago(age)}.'
            '${latest.pumpActive ? ' The pump ran during this interval.' : ''}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          if (p.isStale)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sensors_off, color: Colors.orange, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No new average for ${_duration(age)}. Check that the gateway and the sensor node are powered and in range.',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          if (p.fromCache)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'You\'re offline. Showing the last saved data.',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ),
        ],
      );
    }

    return Container(
      decoration: _panel(),
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: content),
          IconButton(
            icon: const Icon(Icons.notifications_none, color: Colors.white70),
            tooltip: 'Last 6 hours summary',
            onPressed: () => _showSummarySheet(context, p.last24h),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------- chart card
  Widget _buildChartCard(
    HistoryProvider p,
    List<MoistureRecord> records,
    DateTime now,
  ) {
    final stats = p.stats;
    return Container(
      decoration: _panel(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Last 24 hours',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _legendLine(_moistureColor, 'Moisture'),
              _legendLine(_humidityColor, 'Humidity'),
              _legendBox(_pumpColor.withValues(alpha: 0.45), 'Pump on'),
              _legendBox(
                Colors.greenAccent.withValues(alpha: 0.25),
                'Ideal ${_dryBelow.round()}–${_wetFrom.round()}%',
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 240,
            child:
                records.isEmpty
                    ? const Center(
                      child: Text(
                        'No readings in the last 24 hours',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                    : _buildChart(records, now),
          ),
          if (stats != null) ...[
            const SizedBox(height: 12),
            const Divider(color: Colors.white24, height: 1),
            const SizedBox(height: 12),
            _buildStats(stats),
          ],
        ],
      ),
    );
  }

  Widget _legendLine(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ],
  );

  Widget _legendBox(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ],
  );

  Widget _buildStats(HistoryStats s) {
    final t = DateFormat('h:mm a');
    final lastPump = s.lastPump;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _stat(
                'Average moisture',
                '${s.avgMoisture.round()}%',
                s.avgHumidity == null
                    ? null
                    : 'Humidity ${s.avgHumidity!.round()}%',
              ),
            ),
            Expanded(
              child: _stat(
                'Pump on',
                s.pumpIntervals == 0
                    ? 'Not today'
                    : 'Up to ${_duration(s.pumpTimeUpTo)}',
                s.pumpIntervals == 0
                    ? null
                    : '${s.pumpIntervals} interval${s.pumpIntervals > 1 ? 's' : ''}, last ${t.format(lastPump!)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _stat(
                'Lowest',
                '${s.lowest.averageMoisture.round()}%',
                'at ${t.format(s.lowest.timestamp)}',
              ),
            ),
            Expanded(
              child: _stat(
                'Highest',
                '${s.highest.averageMoisture.round()}%',
                'at ${t.format(s.highest.timestamp)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          s.coverage >= 0.95
              ? '${s.count} of ${HistoryProvider.expectedPerDay} readings received.'
              : '${s.count} of ${HistoryProvider.expectedPerDay} readings received. Gaps in the lines mean no average was saved for that time.',
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    );
  }

  Widget _stat(String label, String value, String? note) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 2),
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      if (note != null)
        Text(note, style: const TextStyle(color: Colors.white54, fontSize: 11)),
    ],
  );

  /// X axis = minutes since exactly 24 h ago, so the chart always covers the
  /// full day and ends at "now". Lines break where a 10-minute window is missing.
  Widget _buildChart(List<MoistureRecord> records, DateTime now) {
    final nowMin = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    final axisStart = nowMin.subtract(HistoryProvider.chartSpan);
    final maxX = nowMin.difference(axisStart).inMinutes.toDouble(); // 1440

    double xOf(DateTime t) => t.difference(axisStart).inSeconds / 60.0;
    DateTime timeAt(double x) => axisStart.add(Duration(minutes: x.round()));
    bool isTick(double x) {
      final t = timeAt(x);
      return t.minute == 0 && t.hour % 4 == 0;
    }

    final byX = <double, MoistureRecord>{
      for (final r in records) xOf(r.timestamp): r,
    };

    List<FlSpot> spotsFor(double? Function(MoistureRecord) pick) {
      final spots = <FlSpot>[];
      DateTime? prev;
      void breakLine() {
        if (spots.isNotEmpty && !spots.last.isNull())
          spots.add(FlSpot.nullSpot);
        prev = null;
      }

      for (final r in records) {
        final v = pick(r);
        if (v == null) {
          breakLine();
          continue;
        }
        if (prev != null &&
            r.timestamp.difference(prev!) > HistoryProvider.maxGap) {
          breakLine();
        }
        spots.add(FlSpot(xOf(r.timestamp), v));
        prev = r.timestamp;
      }
      return spots;
    }

    LineChartBarData line(
      List<FlSpot> spots,
      Color color, {
      bool fill = false,
    }) {
      return LineChartBarData(
        spots: spots,
        isCurved: true,
        preventCurveOverShooting: true,
        barWidth: 2.5,
        color: color,
        belowBarData: BarAreaData(
          show: fill,
          color: color.withValues(alpha: 0.14),
        ),
        // An isolated reading (gaps on both sides) would be invisible as a
        // line, so draw it as a dot.
        dotData: FlDotData(
          show: true,
          checkToShowDot: (spot, bar) {
            final i = bar.spots.indexOf(spot);
            final before = i <= 0 || bar.spots[i - 1].isNull();
            final after =
                i >= bar.spots.length - 1 || bar.spots[i + 1].isNull();
            return before && after;
          },
          getDotPainter:
              (s, pct, bar, i) =>
                  FlDotCirclePainter(radius: 2.5, color: color, strokeWidth: 0),
        ),
      );
    }

    // Pump bands: each "on" record covers its 10-minute window; merge neighbours.
    final bands = <VerticalRangeAnnotation>[];
    double? bandStart, bandEnd;
    for (final r in records.where((r) => r.pumpActive)) {
      final x1 = math.max(0.0, xOf(r.windowStart));
      final x2 = xOf(r.timestamp);
      if (bandEnd != null && x1 <= bandEnd + 0.5) {
        bandEnd = x2;
      } else {
        if (bandStart != null) {
          bands.add(
            VerticalRangeAnnotation(
              x1: bandStart,
              x2: bandEnd!,
              color: _pumpColor.withValues(alpha: 0.28),
            ),
          );
        }
        bandStart = x1;
        bandEnd = x2;
      }
    }
    if (bandStart != null) {
      bands.add(
        VerticalRangeAnnotation(
          x1: bandStart,
          x2: bandEnd!,
          color: _pumpColor.withValues(alpha: 0.28),
        ),
      );
    }

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: 0,
        maxY: 100,
        clipData: const FlClipData.all(),
        borderData: FlBorderData(show: false),
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: [
            HorizontalRangeAnnotation(
              y1: _dryBelow,
              y2: _wetFrom,
              color: Colors.greenAccent.withValues(alpha: 0.08),
            ),
          ],
          verticalRangeAnnotations: bands,
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: true,
          horizontalInterval: 25,
          verticalInterval: 1,
          checkToShowVerticalLine: isTick,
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
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: 25,
              getTitlesWidget:
                  (v, meta) => Text(
                    '${v.toInt()}%',
                    style: const TextStyle(color: Colors.white70, fontSize: 9),
                  ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: 1, // minute resolution; only 4-hour marks draw a label
              getTitlesWidget: (v, meta) {
                if (!isTick(v)) return const SizedBox.shrink();
                final t = timeAt(v);
                final midnight = t.hour == 0;
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    midnight
                        ? DateFormat('EEE').format(t)
                        : DateFormat('h a').format(t),
                    style: TextStyle(
                      color: midnight ? Colors.white : Colors.white70,
                      fontWeight: midnight ? FontWeight.w700 : FontWeight.w400,
                      fontSize: 9,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          line(spotsFor((r) => r.averageMoisture), _moistureColor, fill: true),
          line(spotsFor((r) => r.humidity), _humidityColor),
        ],
        lineTouchData: LineTouchData(
          touchSpotThreshold: 24,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => Colors.white.withValues(alpha: 0.92),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (spots) {
              return List<LineTooltipItem?>.generate(spots.length, (i) {
                final s = spots[i];
                final r = byX[s.x];
                if (r == null) return null;
                final head =
                    i == 0
                        ? '${DateFormat('MMM d, h:mm a').format(r.timestamp)}'
                            '${r.pumpActive ? '  (pump on)' : ''}\n'
                        : '';
                final body =
                    s.barIndex == 0
                        ? 'Moisture ${r.averageMoisture.round()}%'
                        : 'Humidity ${s.y.round()}%';
                return LineTooltipItem(
                  '$head$body',
                  const TextStyle(
                    color: Color(0xFF1A3A3A),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                );
              });
            },
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- list
  Widget _buildListHeader(int shown, int total) {
    Widget chip(String label, _PumpFilter value) => ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      showCheckmark: false,
      onSelected: (_) => setState(() => _filter = value),
      labelStyle: TextStyle(
        color: _filter == value ? Colors.white : Colors.white70,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: Colors.blue.withValues(alpha: 0.08),
      selectedColor: Colors.black.withValues(alpha: 0.25),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Readings',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _filter == _PumpFilter.all
              ? '$total ten-minute averages, newest first'
              : '$shown of $total averages',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            chip('All', _PumpFilter.all),
            chip('Pump on', _PumpFilter.on),
            chip('Pump off', _PumpFilter.off),
          ],
        ),
      ],
    );
  }

  Widget _buildDayHeader(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 16, 2, 6),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white70,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _buildRow(MoistureRecord r, double? delta) {
    final status = _status(r.averageMoisture);
    final changed = delta != null && delta.abs() >= 1;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 38,
            decoration: BoxDecoration(
              color: status.color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _windowLabel(r),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      status.label,
                      style: TextStyle(color: status.color, fontSize: 11),
                    ),
                    if (r.humidity != null)
                      Text(
                        'Humidity ${r.humidity!.round()}%',
                        style: const TextStyle(
                          color: _humidityColor,
                          fontSize: 11,
                        ),
                      ),
                    if (r.pumpActive)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.water_drop, size: 11, color: _pumpColor),
                          SizedBox(width: 3),
                          Text(
                            'Pump on',
                            style: TextStyle(color: _pumpColor, fontSize: 11),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${r.averageMoisture.round()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (changed)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      delta > 0 ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 11,
                      color: Colors.white60,
                    ),
                    Text(
                      '${delta.abs().round()}',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------ summary sheet
  void _showSummarySheet(BuildContext context, List<MoistureRecord> chrono) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 6));
    final recent = chrono.where((r) => r.timestamp.isAfter(cutoff)).toList();

    MoistureRecord? high, low;
    for (final r in recent) {
      if (high == null || r.averageMoisture > high.averageMoisture) high = r;
      if (low == null || r.averageMoisture < low.averageMoisture) low = r;
    }
    final pumpRuns =
        recent.where((r) => r.pumpActive).toList().reversed.toList();
    final fmt = DateFormat('h:mm a');

    Widget tile(IconData icon, Color color, String title, MoistureRecord? r) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ListTile(
          leading: Icon(icon, color: color),
          title: Text(title, style: const TextStyle(color: Colors.white70)),
          subtitle: Text(
            r == null
                ? 'No data'
                : '${r.averageMoisture.round()}% at ${fmt.format(r.timestamp)}',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder:
          (ctx) => Container(
            height: MediaQuery.of(ctx).size.height * 0.6,
            margin: const EdgeInsets.all(16),
            decoration: _panel(),
            child: Column(
              children: [
                const SizedBox(height: 16),
                const Text(
                  'Last 6 hours',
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
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        tile(
                          Icons.arrow_upward,
                          Colors.greenAccent,
                          'Highest moisture',
                          high,
                        ),
                        tile(
                          Icons.arrow_downward,
                          Colors.redAccent,
                          'Lowest moisture',
                          low,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          pumpRuns.isEmpty
                              ? 'The pump did not run in the last 6 hours.'
                              : 'The pump ran in ${pumpRuns.length} of the last ${recent.length} ten-minute intervals, up to ${_duration(HistoryProvider.windowLength * pumpRuns.length)} in total.',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        if (pumpRuns.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Most recent pump intervals',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                            ),
                          ),
                          for (final r in pumpRuns.take(10))
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.water_drop,
                                color: _pumpColor,
                                size: 18,
                              ),
                              title: Text(
                                '${DateFormat('MMM d').format(r.timestamp)}, ${_windowLabel(r)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                              trailing: Text(
                                '${r.averageMoisture.round()}%',
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ),
                        ],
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
}
