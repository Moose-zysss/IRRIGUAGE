import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/history_provider.dart';

class PeriodState {
  const PeriodState({
    required this.records,
    required this.loading,
    required this.error,
    required this.retry,
  });

  final List<MoistureRecord> records; // chronological
  final bool loading;
  final Object? error;
  final VoidCallback retry;
}

/// Supplies the records of one [ChartPeriod]: instantly from the live listener
/// when it already covers the period, otherwise from a cached one-off read.
class PeriodLoader extends StatefulWidget {
  const PeriodLoader({super.key, required this.period, required this.builder});

  final ChartPeriod period;
  final Widget Function(BuildContext context, PeriodState state) builder;

  @override
  State<PeriodLoader> createState() => _PeriodLoaderState();
}

class _PeriodLoaderState extends State<PeriodLoader> {
  Future<List<MoistureRecord>>? _future;
  String? _key;
  int _version = -1;
  bool _force = false;

  void _retry() => setState(() {
        _force = true;
        _future = null;
      });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HistoryProvider>();
    final period = widget.period;

    if (provider.canServeLive(period)) {
      return widget.builder(
        context,
        PeriodState(
          records: provider.liveFor(period),
          loading: false,
          error: null,
          retry: _retry,
        ),
      );
    }

    if (_future == null || _key != period.key || _version != provider.dataVersion) {
      _key = period.key;
      _version = provider.dataVersion;
      _future = provider.loadPeriod(period, force: _force);
      _force = false;
    }

    return FutureBuilder<List<MoistureRecord>>(
      future: _future,
      builder: (ctx, snap) => widget.builder(
        ctx,
        PeriodState(
          records: snap.data ?? const [],
          loading: snap.connectionState != ConnectionState.done,
          error: snap.error,
          retry: _retry,
        ),
      ),
    );
  }
}
