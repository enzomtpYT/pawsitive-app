import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../../../../core/network/telemetry_service.dart';
import '../../../../core/wear/wear_companion_service.dart';
import '../../../stats/domain/hrv_calculator.dart';

class HeartRateScreen extends StatefulWidget {
  const HeartRateScreen({super.key});

  @override
  State<HeartRateScreen> createState() => _HeartRateScreenState();
}

class _HeartRateScreenState extends State<HeartRateScreen>
    with AutomaticKeepAliveClientMixin {
  final TelemetryService _telemetry = TelemetryService.instance;
  final TextEditingController _watchCodeController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  String _statsRange = '24h';
  Map<String, dynamic>? _serverStats;
  bool _loadingStats = false;

  bool _approvingWatch = false;
  bool _autoPairingWatch = false;
  ({bool ok, String text})? _watchPairFeedback;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void dispose() {
    _watchCodeController.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    if (!mounted) return;
    setState(() => _loadingStats = true);
    final data = await _telemetry.fetchStatistics(timeRange: _statsRange);
    if (mounted) {
      setState(() {
        _serverStats = data;
        _loadingStats = false;
      });
    }
  }

  ({String label, Color color}) _zoneForBpm(int? bpm, ColorScheme scheme) {
    if (bpm == null || bpm <= 0) {
      return (label: 'Idle', color: scheme.outline);
    }
    if (bpm < 95) return (label: 'Resting', color: const Color(0xFF66BB6A));
    if (bpm < 120) return (label: 'Light', color: const Color(0xFF9CCC65));
    if (bpm < 145) return (label: 'Cardio', color: const Color(0xFFFFA726));
    return (label: 'Peak', color: const Color(0xFFEF5350));
  }

  ({String label, Color color}) _recoveryStyle(
    RecoveryStatus? status,
    ColorScheme scheme,
  ) {
    switch (status) {
      case RecoveryStatus.high:
        return (label: 'High Recovery', color: const Color(0xFF4CAF50));
      case RecoveryStatus.balanced:
        return (label: 'Balanced', color: const Color(0xFF26A69A));
      case RecoveryStatus.low:
        return (label: 'Low / Strained', color: const Color(0xFFFFA726));
      case null:
        return (label: 'Awaiting RR Data', color: scheme.outline);
    }
  }

  Future<void> _handleApproveWatch() async {
    final code = _watchCodeController.text.trim();
    setState(() {
      _approvingWatch = true;
      _watchPairFeedback = null;
    });
    final res = await _telemetry.approveWatchPairingCode(code);
    if (!mounted) return;
    setState(() {
      _approvingWatch = false;
      _watchPairFeedback = (ok: res.ok, text: res.message);
      if (res.ok) _watchCodeController.clear();
    });
  }

  Future<void> _handleAutoPairWatch() async {
    setState(() {
      _autoPairingWatch = true;
      _watchPairFeedback = null;
    });
    final res = await WearCompanionService.instance.autoPairConnectedWatch();
    if (!mounted) return;
    setState(() {
      _autoPairingWatch = false;
      _watchPairFeedback = (ok: res.ok, text: res.message);
    });
  }

  void _showBleDevicePicker(BuildContext context) {
    _telemetry.startScan();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final sheetTheme = Theme.of(sheetCtx);
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.68,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Bluetooth LE Heart Rate Monitors',
                      style: sheetTheme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    ValueListenableBuilder<TelemetryState>(
                      valueListenable: _telemetry.stateNotifier,
                      builder: (_, state, __) {
                        return state.isScanning
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : IconButton(
                                icon: const Icon(Icons.refresh_rounded),
                                onPressed: () => _telemetry.startScan(),
                              );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Select your Heart Rate strap, armband, or sensor (0x180D GATT):',
                  style: sheetTheme.textTheme.bodySmall?.copyWith(
                    color: sheetTheme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: StreamBuilder<List<ScanResult>>(
                    stream: _telemetry.scanResults,
                    builder: (ctx, snapshot) {
                      final results = (snapshot.data ?? [])
                          .where((r) =>
                              r.device.platformName.isNotEmpty ||
                              r.advertisementData.advName.isNotEmpty)
                          .toList();

                      if (results.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bluetooth_searching_rounded,
                                size: 40,
                                color: sheetTheme.colorScheme.outline,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Scanning for nearby BLE devices...',
                                style: TextStyle(color: sheetTheme.colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.separated(
                        itemCount: results.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, index) {
                          final r = results[index];
                          final name = r.device.platformName.isNotEmpty
                              ? r.device.platformName
                              : r.advertisementData.advName;
                          final isHr = r.advertisementData.serviceUuids
                              .contains(TelemetryService.heartRateServiceUuid);

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              isHr ? Icons.favorite_rounded : Icons.bluetooth_rounded,
                              color: isHr ? const Color(0xFFEF5350) : null,
                            ),
                            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              'RSSI: ${r.rssi} dBm • ${r.device.remoteId.str}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: FilledButton.tonal(
                              child: const Text('Connect'),
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                Navigator.pop(sheetCtx);
                                final ok = await _telemetry.connectToBleDevice(r.device);
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ok
                                          ? 'Connected to $name! Streaming live telemetry.'
                                          : 'Failed to connect to $name.',
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() => _telemetry.stopScan());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Heart Rate'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh telemetry statistics',
            onPressed: _loadStats,
          ),
        ],
      ),
      body: ValueListenableBuilder<TelemetryState>(
        valueListenable: _telemetry.stateNotifier,
        builder: (context, state, _) {
          final zone = _zoneForBpm(state.latestBpm, scheme);
          final samples = state.recentSamples;
          final int? sessionMin = samples.isNotEmpty
              ? samples.map((s) => s.bpm).reduce(math.min)
              : null;
          final int? sessionMax = samples.isNotEmpty
              ? samples.map((s) => s.bpm).reduce(math.max)
              : null;
          final int? sessionAvg = samples.isNotEmpty
              ? (samples.fold<int>(0, (a, s) => a + s.bpm) / samples.length).round()
              : null;

          final statusLabel = state.ingestionPaused
              ? 'Paused'
              : state.bleStreaming
                  ? 'Live · ${state.deviceName ?? 'BLE'}'
                  : state.wsConnected
                      ? 'Live · WS'
                      : 'Offline';
          final statusColor = state.ingestionPaused
              ? scheme.error
              : state.isLive
                  ? const Color(0xFF66BB6A)
                  : scheme.outline;

          final minStat = (_serverStats?['minimum_beats_per_minute'] as num?)?.toInt() ?? 0;
          final avgStat = (_serverStats?['average_beats_per_minute'] as num?)?.toInt() ?? 0;
          final maxStat = (_serverStats?['maximum_beats_per_minute'] as num?)?.toInt() ?? 0;
          final activeSec =
              (_serverStats?['streamed_duration_in_seconds'] as num?)?.toInt() ??
                  (_serverStats?['ACTIVE_TIME_SECONDS'] as num?)?.toInt() ??
                  0;
          final calories = (_serverStats?['calories_burned_in_kcal'] as num?)?.toInt() ??
              (_serverStats?['CALORIES_BURNED'] as num?)?.toInt() ??
              0;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              // 1. Live BPM Hero Card
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Status & Battery Chips Row
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildPill(
                            label: statusLabel,
                            color: statusColor,
                            leadingDot: true,
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (state.batteryPercent != null) ...[
                                _buildPill(
                                  label: '${state.batteryPercent}%',
                                  color: scheme.onSurfaceVariant,
                                  icon: Icons.battery_std_rounded,
                                  bgColor: scheme.surfaceContainerHighest,
                                ),
                                const SizedBox(width: 6),
                              ],
                              _buildPill(
                                label: zone.label,
                                color: zone.color,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Center BPM Readout
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(Icons.favorite_rounded, color: zone.color, size: 40),
                          const SizedBox(width: 12),
                          Text(
                            state.latestBpm != null ? '${state.latestBpm}' : '--',
                            style: theme.textTheme.displayMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              height: 1,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Text(
                              'BPM',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        state.statusMessage,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Session Min / Avg / Max
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.45)),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildMiniMetric(theme, 'Session Min', sessionMin?.toString() ?? '--'),
                            _buildMiniMetric(theme, 'Session Avg', sessionAvg?.toString() ?? '--'),
                            _buildMiniMetric(theme, 'Session Max', sessionMax?.toString() ?? '--'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Controls
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!state.wsConnected)
                            FilledButton.icon(
                              icon: const Icon(Icons.sensors_rounded, size: 18),
                              label: const Text('Live Stream'),
                              onPressed: () => _telemetry.connectWebSocket(),
                            )
                          else
                            OutlinedButton.icon(
                              icon: const Icon(Icons.link_off_rounded, size: 18),
                              label: const Text('Disconnect WS'),
                              onPressed: () => _telemetry.disconnectWebSocket(),
                            ),
                          if (!state.bleStreaming)
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.bluetooth_searching_rounded, size: 18),
                              label: const Text('Pair BLE'),
                              onPressed: () => _showBleDevicePicker(context),
                            )
                          else
                            OutlinedButton.icon(
                              icon: const Icon(Icons.bluetooth_connected_rounded, size: 18),
                              label: Text('Disconnect ${state.deviceName ?? 'BLE'}'),
                              onPressed: () => _telemetry.disconnectBleDevice(),
                            ),
                          OutlinedButton.icon(
                            icon: Icon(
                              state.ingestionPaused
                                  ? Icons.play_arrow_rounded
                                  : Icons.pause_rounded,
                              size: 18,
                            ),
                            label: Text(state.ingestionPaused ? 'Resume' : 'Pause'),
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final ok = await _telemetry.setIngestionPaused(!state.ingestionPaused);
                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? (!state.ingestionPaused
                                            ? 'Telemetry ingestion paused'
                                            : 'Telemetry ingestion resumed')
                                        : 'Failed to toggle pause (check server sync settings)',
                                  ),
                                ),
                              );
                            },
                          ),
                          if (samples.isNotEmpty)
                            TextButton.icon(
                              icon: const Icon(Icons.restart_alt_rounded, size: 18),
                              label: const Text('Clear'),
                              onPressed: _telemetry.clearSamples,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 1b. HRV (RMSSD / SDNN) & Recovery Card
              Builder(
                builder: (context) {
                  final hrv = state.latestHrv;
                  final recovery = _recoveryStyle(hrv?.recoveryStatus, scheme);
                  return Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.monitor_heart_rounded,
                                    color: scheme.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'HRV & Recovery',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              _buildPill(
                                label: recovery.label,
                                color: recovery.color,
                                leadingDot: hrv != null,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildMiniMetric(
                                theme,
                                'RMSSD',
                                hrv != null
                                    ? '${hrv.rmssdMs.toStringAsFixed(1)} ms'
                                    : '--',
                              ),
                              _buildMiniMetric(
                                theme,
                                'SDNN',
                                (hrv != null && hrv.sdnnMs > 0)
                                    ? '${hrv.sdnnMs.toStringAsFixed(1)} ms'
                                    : '--',
                              ),
                              _buildMiniMetric(
                                theme,
                                'RR Beats',
                                (hrv != null && hrv.validIntervalCount > 0)
                                    ? '${hrv.validIntervalCount}'
                                    : '--',
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            hrv != null
                                ? 'Live beat-to-beat variability computed on-device and auto-saved to daily health metrics.'
                                : 'Pair a Bluetooth LE heart rate strap that transmits RR-intervals (0x2A37) for live HRV & recovery insights.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),

              // 2. Real-Time Waveform Card
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Real-Time Telemetry Stream',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            samples.isNotEmpty ? '${samples.length} samples' : '60s window',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: state.isLive ? const Color(0xFF66BB6A) : scheme.outline,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 132,
                        width: double.infinity,
                        child: samples.length < 2
                            ? Container(
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.monitor_heart_outlined,
                                        color: scheme.outline, size: 26),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Connect Live Stream or Pair BLE to view waveform',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Semantics(
                                label: 'Real-time heart rate waveform: ${samples.length} samples, '
                                    'latest ${state.latestBpm ?? 0} BPM, '
                                    'session min ${sessionMin ?? 0}, average ${sessionAvg ?? 0}, max ${sessionMax ?? 0} BPM',
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
                                    child: CustomPaint(
                                      painter: _LiveWaveformPainter(
                                        samples: samples,
                                        lineColor: zone.color,
                                        gridColor: scheme.outlineVariant.withValues(alpha: 0.35),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 3. Telemetry Window Statistics Card
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Window Statistics',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          if (_loadingStats)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: '24h', label: Text('24H')),
                            ButtonSegment(value: '7d', label: Text('7D')),
                            ButtonSegment(value: '30d', label: Text('30D')),
                          ],
                          selected: {_statsRange},
                          showSelectedIcon: false,
                          onSelectionChanged: (sel) {
                            setState(() => _statsRange = sel.first);
                            _loadStats();
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      GridView.count(
                        crossAxisCount: 3,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 1.35,
                        children: [
                          _buildStatTile(theme, 'Min', '$minStat', 'bpm', const Color(0xFF66BB6A)),
                          _buildStatTile(theme, 'Avg', '$avgStat', 'bpm', scheme.primary),
                          _buildStatTile(theme, 'Max', '$maxStat', 'bpm', const Color(0xFFEF5350)),
                          _buildStatTile(
                            theme,
                            'Active',
                            '${(activeSec / 60).round()}',
                            'min',
                            const Color(0xFFFFA726),
                          ),
                          _buildStatTile(
                            theme,
                            'Burn',
                            '$calories',
                            'kcal',
                            const Color(0xFFFF7043),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 4. Pair Wear OS Watch Card
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.watch_rounded, color: scheme.primary, size: 22),
                          const SizedBox(width: 8),
                          Text(
                            'Pair Wear OS Watch',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Open Pawsitive WatchApp, tap Link to get a 6-digit code, and approve it below.',
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _watchCodeController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 4,
                                fontFamily: 'monospace',
                              ),
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: '000000',
                                isDense: true,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.tonalIcon(
                            icon: _approvingWatch
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.link_rounded, size: 18),
                            label: const Text('Approve'),
                            onPressed: _approvingWatch || _watchCodeController.text.trim().length != 6
                                ? null
                                : _handleApproveWatch,
                          ),
                        ],
                      ),
                      if (defaultTargetPlatform != TargetPlatform.iOS) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: _autoPairingWatch
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.watch_rounded, size: 18),
                            label: const Text('Auto-Pair Connected Watch (Bluetooth)'),
                            onPressed: _autoPairingWatch ? null : _handleAutoPairWatch,
                          ),
                        ),
                      ],
                      if (_watchPairFeedback != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: (_watchPairFeedback!.ok ? Colors.green : scheme.error)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _watchPairFeedback!.ok
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.error_outline_rounded,
                                size: 16,
                                color: _watchPairFeedback!.ok ? Colors.green : scheme.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _watchPairFeedback!.text,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPill({
    required String label,
    required Color color,
    bool leadingDot = false,
    IconData? icon,
    Color? bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingDot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetric(ThemeData theme, String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildStatTile(
    ThemeData theme,
    String label,
    String value,
    String unit,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveWaveformPainter extends CustomPainter {
  final List<TelemetrySamplePoint> samples;
  final Color lineColor;
  final Color gridColor;

  final Paint _gridPaint;
  final Paint _linePaint;
  final Paint _fillPaint;

  _LiveWaveformPainter({
    required this.samples,
    required this.lineColor,
    required this.gridColor,
  })  : _gridPaint = Paint()
          ..strokeWidth = 1
          ..color = gridColor,
        _linePaint = Paint()
          ..strokeWidth = 2.4
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = lineColor,
        _fillPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2) return;
    const padY = 12.0;
    final usableH = size.height - padY * 2;

    for (final refBpm in const [60, 100, 140]) {
      final y = size.height - padY - ((refBpm - 50) / 130.0) * usableH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), _gridPaint);
    }

    final path = Path();
    for (int i = 0; i < samples.length; i++) {
      final x = (i / (samples.length - 1)) * size.width;
      final clamped = samples[i].bpm.clamp(50, 180);
      final y = size.height - padY - ((clamped - 50) / 130.0) * usableH;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    _fillPaint.shader = LinearGradient(
      colors: [lineColor.withValues(alpha: 0.32), lineColor.withValues(alpha: 0.0)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, _fillPaint);
    canvas.drawPath(path, _linePaint);
  }

  @override
  bool shouldRepaint(covariant _LiveWaveformPainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.gridColor != gridColor;
}
