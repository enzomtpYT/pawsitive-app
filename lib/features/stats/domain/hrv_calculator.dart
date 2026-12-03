import 'dart:math' as math;

enum RecoveryStatus {
  high('High Recovery'),
  balanced('Balanced'),
  low('Low / Strained');

  final String label;
  const RecoveryStatus(this.label);
}

class HrvMetrics {
  final double rmssdMs;
  final double sdnnMs;
  final double meanRrMs;
  final int validIntervalCount;
  final RecoveryStatus recoveryStatus;

  const HrvMetrics({
    required this.rmssdMs,
    required this.sdnnMs,
    required this.meanRrMs,
    required this.validIntervalCount,
    required this.recoveryStatus,
  });
}

/// Pure-Dart HRV calculator computing physiological RMSSD, SDNN, and recovery status
/// from BLE GATT 0x2A37 RR-intervals (in milliseconds).
class HrvCalculator {
  static const double minPhysiologicalRrMs = 250.0; // 240 BPM ceiling
  static const double maxPhysiologicalRrMs = 2500.0; // 24 BPM floor

  /// Filters out non-physiological RR-intervals (`250..2500` ms) and ectopic outliers
  /// deviating by more than 25% from the median when >= 4 intervals are present.
  static List<double> filterIntervals(List<double> rawRrIntervalsMs) {
    final inRange = rawRrIntervalsMs
        .where((rr) =>
            rr.isFinite && rr >= minPhysiologicalRrMs && rr <= maxPhysiologicalRrMs)
        .toList();
    if (inRange.length < 4) return inRange;

    final sorted = List<double>.from(inRange)..sort();
    final mid = sorted.length ~/ 2;
    final median = sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2.0;
    if (median <= 0) return inRange;

    final cleaned = inRange
        .where((rr) => (rr - median).abs() / median <= 0.25)
        .toList();
    return cleaned.length >= 2 ? cleaned : inRange;
  }

  /// Classifies autonomic recovery status from RMSSD (ms).
  static RecoveryStatus classifyRecovery(double rmssdMs) {
    if (rmssdMs >= 60.0) return RecoveryStatus.high;
    if (rmssdMs >= 35.0) return RecoveryStatus.balanced;
    return RecoveryStatus.low;
  }

  /// Computes RMSSD and SDNN from a sequence of RR intervals in milliseconds.
  /// Returns `null` when fewer than 2 valid intervals remain after artifact filtering.
  static HrvMetrics? compute(List<double> rawRrIntervalsMs) {
    final valid = filterIntervals(rawRrIntervalsMs);
    if (valid.length < 2) return null;

    double sum = 0.0;
    for (final rr in valid) {
      sum += rr;
    }
    final mean = sum / valid.length;

    double varianceSum = 0.0;
    for (final rr in valid) {
      final diff = rr - mean;
      varianceSum += diff * diff;
    }
    final sdnn = math.sqrt(varianceSum / valid.length);

    double sqDiffSum = 0.0;
    for (int i = 1; i < valid.length; i++) {
      final diff = valid[i] - valid[i - 1];
      sqDiffSum += diff * diff;
    }
    final rmssd = math.sqrt(sqDiffSum / (valid.length - 1));

    return HrvMetrics(
      rmssdMs: rmssd,
      sdnnMs: sdnn,
      meanRrMs: mean,
      validIntervalCount: valid.length,
      recoveryStatus: classifyRecovery(rmssd),
    );
  }
}
