import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/history_provider.dart';
import '../widgets/app_header.dart';
import '../widgets/gradient_background.dart';
import '../widgets/history_style.dart';
import '../widgets/period_loader.dart';
import 'readings_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  ChartRange _range = ChartRange.day;
  int _offset = 0; // 0 = current period, 1 = the one before, ...
  bool _showMoisture = true;
  bool _showHumidity = true;
  PageController _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ actions
  void _setRange(ChartRange r) {
    if (r == _range) return;
    final old = _pages;
    setState(() {
      _range = r;
      _offset = 0;
      _pages = PageController();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _goTo(int offset) {
    if (!_pages.hasClients) return;
    _pages.animateToPage(
      offset,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggle({required bool moisture}) {
    // Error prevention: never allow an empty chart.
    if (moisture) {
      if (_showMoisture && !_showHumidity) return;
      setState(() => _showMoisture = !_showMoisture);
    } else {
      if (_showHumidity && !_showMoisture) return;
      setState(() => _showHumidity = !_showHumidity);
    }
  }

  void _openReadings() {
    final provider = context.read<HistoryProvider>();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => ChangeNotifierProvider<HistoryProvider>.value(
              value: provider,
              child: const ReadingsScreen(),
            ),
      ),
    );
  }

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
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                        children: [
                          _buildNowCard(p),
                          const SizedBox(height: 12),
                          _buildChartCard(p),
                        ],
                      ),
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- now card
  Widget _buildNowCard(HistoryProvider p) {
    final latest = p.latest;
    final now = DateTime.now();

    Widget content;
    if (latest == null) {
      content = Text(
        p.error != null
            ? 'Could not load history. Pull down to try again.'
            : p.loading
            ? 'Loading the latest reading…'
            : 'No readings yet. The first one appears 10 minutes after the gateway connects.',
        style: const TextStyle(color: Colors.white70),
      );
    } else {
      final status = HistoryStyle.status(latest.averageMoisture);
      final age = now.difference(latest.timestamp);
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                      children: [
                        Text(
                          '${latest.averageMoisture.round()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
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
                      color: HistoryStyle.humidity,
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
            'Updated ${HistoryStyle.ago(age)}, average to ${DateFormat('h:mm a').format(latest.timestamp)}.'
            '${latest.pumpActive ? ' Pump was on.' : ''}',
            style: HistoryStyle.caption,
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
                      'No new data for ${HistoryStyle.duration(age)}. Check the gateway and sensor node.',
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
                'Offline. Showing saved data.',
                style: HistoryStyle.note,
              ),
            ),
        ],
      );
    }

    return Container(
      decoration: HistoryStyle.panel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: content,
          ),
          const Divider(color: Colors.white24, height: 1),
          // Clear, labelled entry to the list of readings (replaces the bell,
          // which looked like a notifications button).
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(20),
              ),
              onTap: _openReadings,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.list_alt, color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Readings',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.white70, size: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------- chart card
  Widget _buildChartCard(HistoryProvider p) {
    final period = ChartPeriod(_range, _offset);
    final maxOffset = ChartPeriod.maxOffsetFor(_range);

    return Container(
      decoration: HistoryStyle.panel(),
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // One compact header: previous / title / next / (latest) / range menu.
          Row(
            children: [
              _navButton(
                Icons.chevron_left,
                'Earlier',
                _offset < maxOffset ? () => _goTo(_offset + 1) : null,
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      period.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HistoryStyle.title,
                    ),
                    Text(
                      period.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: HistoryStyle.caption,
                    ),
                  ],
                ),
              ),
              _navButton(
                Icons.chevron_right,
                'Later',
                _offset > 0 ? () => _goTo(_offset - 1) : null,
              ),
              if (_offset > 0)
                _navButton(
                  Icons.last_page,
                  'Back to latest',
                  () => _pages.jumpToPage(0),
                ),
              const SizedBox(width: 6),
              _rangeMenu(),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _buildLegend(),
          ),
          const SizedBox(height: 6),

          // Swipe right = earlier (page 0 is the newest, shown at the right).
          SizedBox(
            height: 200,
            child: PageView.builder(
              key: ValueKey(_range),
              controller: _pages,
              reverse: true,
              itemCount: maxOffset + 1,
              onPageChanged: (i) => setState(() => _offset = i),
              itemBuilder:
                  (ctx, i) => _ChartPage(
                    period: ChartPeriod(_range, i),
                    showMoisture: _showMoisture,
                    showHumidity: _showHumidity,
                  ),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: PeriodLoader(
              period: period,
              builder: (ctx, st) => _StatsSection(period: period, state: st),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navButton(IconData icon, String tooltip, VoidCallback? onTap) {
    return IconButton(
      icon: Icon(icon),
      iconSize: 22,
      tooltip: tooltip,
      onPressed: onTap,
      color: Colors.white,
      disabledColor: Colors.white24,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
    );
  }

  /// Hour / Day / Week / Month as a small drop-down instead of a full-width switch.
  Widget _rangeMenu() {
    const labels = {
      ChartRange.hour: 'Hour',
      ChartRange.day: 'Day',
      ChartRange.week: 'Week',
      ChartRange.month: 'Month',
    };
    return PopupMenuButton<ChartRange>(
      tooltip: 'Chart range',
      color: const Color(0xFF0F3D3D),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: _setRange,
      itemBuilder:
          (_) => [
            for (final r in ChartRange.values)
              PopupMenuItem<ChartRange>(
                value: r,
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child:
                          r == _range
                              ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              )
                              : null,
                    ),
                    Text(
                      labels[r]!,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
          ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              labels[_range]!,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 20, color: Colors.white70),
          ],
        ),
      ),
    );
  }

  /// Short legend. Moisture and humidity double as on/off toggles.
  Widget _buildLegend() {
    return Wrap(
      spacing: 14,
      runSpacing: 0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _seriesToggle(
          'Moisture',
          HistoryStyle.moisture,
          _showMoisture,
          () => _toggle(moisture: true),
        ),
        _seriesToggle(
          'Humidity',
          HistoryStyle.humidity,
          _showHumidity,
          () => _toggle(moisture: false),
        ),
        _legendBox(HistoryStyle.pump.withValues(alpha: 0.45), 'Pump on'),
        _legendBox(Colors.greenAccent.withValues(alpha: 0.25), 'Ideal'),
      ],
    );
  }

  Widget _seriesToggle(String label, Color color, bool on, VoidCallback onTap) {
    return Semantics(
      button: true,
      toggled: on,
      label: '$label line',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 3,
                decoration: BoxDecoration(
                  color: on ? color : Colors.white30,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: on ? Colors.white : Colors.white38,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  decoration: on ? null : TextDecoration.lineThrough,
                  decorationColor: Colors.white38,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legendBox(Color color, String label) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
        ),
      ],
    ),
  );
}

// ===================================================================
// One page of the chart (one hour / day / week / month)
// ===================================================================
class _ChartPage extends StatelessWidget {
  const _ChartPage({
    required this.period,
    required this.showMoisture,
    required this.showHumidity,
  });

  final ChartPeriod period;
  final bool showMoisture;
  final bool showHumidity;

  @override
  Widget build(BuildContext context) {
    return PeriodLoader(
      period: period,
      builder: (ctx, st) {
        if (st.error != null && st.records.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Could not load this period.',
                  style: TextStyle(color: Colors.white70),
                ),
                TextButton(
                  onPressed: st.retry,
                  child: const Text(
                    'Try again',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          );
        }
        if (st.loading) {
          return const Center(
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white70,
              ),
            ),
          );
        }
        final buckets = buildBuckets(st.records, period);
        if (buckets.isEmpty) {
          return Center(
            child: Text(
              period.isCurrent ? 'No readings yet.' : 'No readings saved.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
          );
        }
        return Semantics(
          label:
              'Soil moisture and humidity chart for ${period.title}, ${period.subtitle}',
          child: _buildChart(buckets),
        );
      },
    );
  }

  /// X axis = minutes since the start of the period, so every day, week and
  /// month starts at the left edge and runs to the right.
  Widget _buildChart(List<ChartBucket> buckets) {
    final now = DateTime.now();
    final maxX = period.spanMinutes;
    final gapMin = period.joinGap.inMinutes.toDouble();

    double xOf(DateTime t) => t.difference(period.start).inSeconds / 60.0;
    final byX = <double, ChartBucket>{
      for (final b in buckets) xOf(b.center): b,
    };

    List<FlSpot> spotsFor(double? Function(ChartBucket) pick) {
      final spots = <FlSpot>[];
      double? prevX;
      void breakLine() {
        if (spots.isNotEmpty && !spots.last.isNull()) {
          spots.add(FlSpot.nullSpot);
        }
        prevX = null;
      }

      for (final b in buckets) {
        final v = pick(b);
        final x = xOf(b.center);
        if (v == null) {
          breakLine();
          continue;
        }
        // Small gaps stay connected; long gaps (data missing) break the line.
        if (prevX != null && x - prevX! > gapMin) breakLine();
        spots.add(FlSpot(x, v));
        prevX = x;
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
        curveSmoothness: 0.5,
        preventCurveOverShooting: true,
        isStrokeCapRound: true,
        barWidth: 3.2,
        color: color,
        belowBarData: BarAreaData(
          show: fill,
          gradient: LinearGradient(
            colors: [
              color.withValues(alpha: 0.32),
              color.withValues(alpha: 0.02),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        // Points are hidden; only a reading with no neighbour to join keeps a
        // dot, otherwise it would not be drawn at all. A touch still shows
        // the point it lands on.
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
              (s, pct, bar, i) => FlDotCirclePainter(
                radius: 3,
                color: color,
                strokeWidth: 1.5,
                strokeColor: Colors.white,
              ),
        ),
      );
    }

    // Pump bands (merge neighbouring slots).
    final bands = <VerticalRangeAnnotation>[];
    double? bs, be;
    for (final b in buckets.where((b) => b.pump)) {
      final x1 = math.max(0.0, xOf(b.start));
      final x2 = math.min(maxX, xOf(b.end));
      if (be != null && x1 <= be + 0.5) {
        be = x2;
      } else {
        if (bs != null) {
          bands.add(
            VerticalRangeAnnotation(
              x1: bs,
              x2: be!,
              color: HistoryStyle.pump.withValues(alpha: 0.28),
            ),
          );
        }
        bs = x1;
        be = x2;
      }
    }
    if (bs != null) {
      bands.add(
        VerticalRangeAnnotation(
          x1: bs,
          x2: be!,
          color: HistoryStyle.pump.withValues(alpha: 0.28),
        ),
      );
    }

    final bars = <LineChartBarData>[];
    final kinds = <bool>[]; // true = moisture, false = humidity
    if (showMoisture) {
      bars.add(
        line(spotsFor((b) => b.moisture), HistoryStyle.moisture, fill: true),
      );
      kinds.add(true);
    }
    if (showHumidity) {
      bars.add(line(spotsFor((b) => b.humidity), HistoryStyle.humidity));
      kinds.add(false);
    }

    String tickLabel(DateTime t) => switch (period.range) {
      ChartRange.hour => DateFormat('h:mm').format(t),
      ChartRange.day => DateFormat('h a').format(t),
      ChartRange.week => DateFormat('EEE').format(t),
      ChartRange.month => DateFormat('MMM d').format(t),
    };

    final timeFmt = DateFormat('h:mm a');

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
              y1: HistoryStyle.dryBelow,
              y2: HistoryStyle.wetFrom,
              color: Colors.greenAccent.withValues(alpha: 0.08),
            ),
          ],
          verticalRangeAnnotations: bands,
        ),
        extraLinesData: ExtraLinesData(
          verticalLines: [
            if (period.isCurrent)
              VerticalLine(
                x: xOf(now).clamp(0, maxX).toDouble(),
                color: Colors.white54,
                strokeWidth: 1,
                dashArray: [4, 4],
              ),
          ],
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: true,
          horizontalInterval: 25,
          verticalInterval: period.tickMinutes,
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
              interval: period.tickMinutes,
              getTitlesWidget: (v, meta) {
                if (v >= maxX - 1) return const SizedBox.shrink();
                final t = period.start.add(Duration(minutes: v.round()));
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    tickLabel(t),
                    style: const TextStyle(color: Colors.white70, fontSize: 9),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: bars,
        lineTouchData: LineTouchData(
          touchSpotThreshold: 24,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => Colors.white.withValues(alpha: 0.92),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (spots) {
              return List<LineTooltipItem?>.generate(spots.length, (i) {
                final s = spots[i];
                final b = byX[s.x];
                if (b == null) return null;
                // Hour / day points are time slots, week / month points are days.
                final when =
                    (period.range == ChartRange.week ||
                            period.range == ChartRange.month)
                        ? DateFormat('EEE, MMM d').format(b.start)
                        : '${DateFormat('EEE, MMM d').format(b.start)}, '
                            '${timeFmt.format(b.start)} – ${timeFmt.format(b.end)}';
                final extra = [
                  if (period.range != ChartRange.hour)
                    '${b.count} reading${b.count == 1 ? '' : 's'}',
                  if (b.pump) 'Pump on',
                ].join(' · ');
                final head =
                    i == 0 ? '$when\n${extra.isEmpty ? '' : '$extra\n'}' : '';
                final avg = period.range == ChartRange.hour ? '' : ' avg';
                final body =
                    kinds[s.barIndex]
                        ? 'Moisture ${b.moisture.round()}%$avg'
                        : 'Humidity ${s.y.round()}%$avg';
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
}

// ===================================================================
// Summary of the selected period
// ===================================================================
class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.period, required this.state});

  final ChartPeriod period;
  final PeriodState state;

  @override
  Widget build(BuildContext context) {
    final r = state.records;
    if (state.loading) {
      return const Text('Calculating…', style: HistoryStyle.note);
    }
    if (r.isEmpty) {
      return const Text('No data to summarise.', style: HistoryStyle.note);
    }

    final now = DateTime.now();
    double sum = 0, humSum = 0;
    int humCount = 0, pump = 0, ideal = 0;
    var lo = r.first, hi = r.first;
    for (final x in r) {
      sum += x.averageMoisture;
      if (x.humidity != null) {
        humSum += x.humidity!;
        humCount++;
      }
      if (x.averageMoisture < lo.averageMoisture) lo = x;
      if (x.averageMoisture > hi.averageMoisture) hi = x;
      if (x.pumpActive) pump++;
      if (x.averageMoisture >= HistoryStyle.dryBelow &&
          x.averageMoisture < HistoryStyle.wetFrom) {
        ideal++;
      }
    }
    final n = r.length;
    final until = period.end.isBefore(now) ? period.end : now;
    final expected = math.max(
      n,
      until.difference(period.start).inMinutes ~/ 10,
    );
    final stamp = DateFormat(
      (period.range == ChartRange.hour || period.range == ChartRange.day)
          ? 'h:mm a'
          : 'MMM d',
    );
    final avgStatus = HistoryStyle.status(sum / n);

    Widget cell(String label, String value, String? note, {Color? color}) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: HistoryStyle.label),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    color == null
                        ? HistoryStyle.value
                        : HistoryStyle.value.copyWith(color: color),
              ),
              if (note != null)
                Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HistoryStyle.note,
                ),
            ],
          ),
        );

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            cell(
              'Average',
              '${(sum / n).round()}%',
              humCount == 0
                  ? avgStatus.label
                  : '${avgStatus.label}, humidity ${(humSum / humCount).round()}%',
            ),
            cell(
              'In range',
              '${(ideal * 100 / n).round()}%',
              '${HistoryStyle.dryBelow.round()}–${HistoryStyle.wetFrom.round()}% moisture',
            ),
            cell(
              'Pump on',
              '$pump',
              pump == 0
                  ? 'Never turned on'
                  : (pump == 1 ? 'time turned on' : 'times turned on'),
              color: pump == 0 ? null : HistoryStyle.pump,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            cell(
              'Lowest',
              '${lo.averageMoisture.round()}%',
              stamp.format(lo.timestamp),
            ),
            cell(
              'Highest',
              '${hi.averageMoisture.round()}%',
              stamp.format(hi.timestamp),
            ),
            cell('Readings', '$n', 'of $expected'),
          ],
        ),
      ],
    );
  }
}
