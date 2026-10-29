import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/history_provider.dart';
import '../widgets/gradient_background.dart';
import '../widgets/history_style.dart';
import '../widgets/period_loader.dart';

/// Same colour as the temperature line on the History chart (#D64545).
const Color _temperatureColor = Color(0xFFD64545);

enum _PumpFilter { all, on, off }

/// Opened from the "Readings" row on the History screen. Lists the saved
/// 10-minute averages of one day, with day navigation and a pump filter.
class ReadingsScreen extends StatefulWidget {
  const ReadingsScreen({super.key});

  @override
  State<ReadingsScreen> createState() => _ReadingsScreenState();
}

class _ReadingsScreenState extends State<ReadingsScreen> {
  int _offset = 0; // days back from today
  _PumpFilter _filter = _PumpFilter.all;

  ChartPeriod get _period => ChartPeriod(ChartRange.day, _offset);

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final first = DateTime(
      today.year,
      today.month,
      today.day - ChartPeriod.maxOffsetFor(ChartRange.day),
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: _period.start,
      firstDate: first,
      lastDate: today,
      helpText: 'Show readings for',
    );
    if (picked == null) return;
    final t = DateTime(today.year, today.month, today.day);
    final d = DateTime(picked.year, picked.month, picked.day);
    setState(
      () =>
          _offset =
              t
                  .difference(d)
                  .inDays
                  .clamp(0, ChartPeriod.maxOffsetFor(ChartRange.day))
                  .toInt(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final period = _period;
    final maxOffset = ChartPeriod.maxOffsetFor(ChartRange.day);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const Expanded(
                      child: Text(
                        'Readings',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Day navigator
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous day',
                      icon: const Icon(Icons.chevron_left),
                      color: Colors.white,
                      disabledColor: Colors.white24,
                      onPressed:
                          _offset < maxOffset
                              ? () => setState(() => _offset++)
                              : null,
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _pickDate,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            children: [
                              Text(
                                period.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    period.subtitle,
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.calendar_today,
                                    size: 12,
                                    color: Colors.white60,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next day',
                      icon: const Icon(Icons.chevron_right),
                      color: Colors.white,
                      disabledColor: Colors.white24,
                      onPressed:
                          _offset > 0 ? () => setState(() => _offset--) : null,
                    ),
                  ],
                ),
              ),

              // Filter: show every reading, or only those with the pump on / off
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _buildFilter(),
                ),
              ),

              Expanded(
                child: PeriodLoader(
                  period: period,
                  builder: (ctx, st) => _buildList(ctx, st),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const Color _menuInk = Color(0xFF0F3D3D);

  static const Map<_PumpFilter, String> _filterLabels = {
    _PumpFilter.all: 'All readings',
    _PumpFilter.on: 'Pump on',
    _PumpFilter.off: 'Pump off',
  };

  /// Drop-down filter. The button and the menu items set their text colours
  /// explicitly, so nothing depends on the theme: white on the dark pill,
  /// white on the dark menu.
  Widget _buildFilter() {
    return PopupMenuButton<_PumpFilter>(
      tooltip: 'Filter readings',
      initialValue: _filter,
      color: _menuInk,
      elevation: 6,
      offset: const Offset(0, 44),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
      ),
      onSelected: (v) => setState(() => _filter = v),
      itemBuilder:
          (_) => [
            for (final f in _PumpFilter.values)
              PopupMenuItem<_PumpFilter>(
                value: f,
                height: 44,
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child:
                          f == _filter
                              ? const Icon(
                                Icons.check,
                                size: 18,
                                color: Colors.greenAccent,
                              )
                              : null,
                    ),
                    Text(
                      _filterLabels[f]!,
                      style: TextStyle(
                        color: f == _filter ? Colors.greenAccent : Colors.white,
                        fontSize: 14,
                        fontWeight:
                            f == _filter ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
          ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.filter_list, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            const Text(
              'Show:',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              _filterLabels[_filter]!,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 24, color: Colors.white),
          ],
        ),
      ),
    );
  }

  Widget _message(String text, {VoidCallback? action, String? actionLabel}) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
        if (action != null)
          Center(
            child: TextButton(
              onPressed: action,
              child: Text(
                actionLabel ?? 'Try again',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildList(BuildContext context, PeriodState st) {
    final provider = context.read<HistoryProvider>();

    if (st.error != null && st.records.isEmpty) {
      return _message(
        'Could not load the readings for this day.',
        action: st.retry,
      );
    }
    if (st.loading) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: Colors.white70,
        ),
      );
    }

    final records = st.records; // chronological
    if (records.isEmpty) {
      return RefreshIndicator(
        onRefresh: provider.refresh,
        child: _message(
          _offset == 0
              ? 'No readings yet today. A new average is saved every 10 minutes while the gateway is online.'
              : 'No readings were saved on this day.',
        ),
      );
    }

    // Change versus the previous reading, only when no window was missed.
    final deltas = <String, double>{};
    for (var i = 1; i < records.length; i++) {
      final gap = records[i].timestamp.difference(records[i - 1].timestamp);
      if (gap <= HistoryProvider.maxGap) {
        deltas[records[i].id] =
            records[i].averageMoisture - records[i - 1].averageMoisture;
      }
    }

    final pumpCount = records.where((r) => r.pumpActive).length;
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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _filter == _PumpFilter.all
                  ? '${records.length} readings, newest first. Pump on in $pumpCount.'
                  : '${shown.length} of ${records.length} readings',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: provider.refresh,
            child:
                shown.isEmpty
                    ? _message('No readings match this filter.')
                    : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: shown.length,
                      itemBuilder:
                          (ctx, i) => _row(shown[i], deltas[shown[i].id]),
                    ),
          ),
        ),
      ],
    );
  }

  Widget _row(MoistureRecord r, double? delta) {
    final status = HistoryStyle.status(r.averageMoisture);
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
                  HistoryStyle.windowLabel(r),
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
                          color: HistoryStyle.humidity,
                          fontSize: 11,
                        ),
                      ),
                    if (r.temperature != null)
                      Text(
                        'Temp ${r.temperature!.toStringAsFixed(1)}°C',
                        style: const TextStyle(
                          color: _temperatureColor,
                          fontSize: 11,
                        ),
                      ),
                    if (r.pumpActive)
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.water_drop,
                            size: 11,
                            color: HistoryStyle.pump,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Pump on',
                            style: TextStyle(
                              color: HistoryStyle.pump,
                              fontSize: 11,
                            ),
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
}
