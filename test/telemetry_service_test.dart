import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawsitive/core/network/telemetry_service.dart';

void main() {
  group('Bluetooth LE GATT Heart Rate (0x180D / 0x2A37) & Battery (0x180F / 0x2A19) Parser', () {
    test('parses 8-bit BPM with sensor contact and RR-intervals', () {
      // Flags: 0x16 = 0b00010110 -> uint8 BPM, contact supported & detected (0b11), RR-interval present
      // BPM: 84
      // RR-interval: 1024 (0x00, 0x04 LE) -> 1000.0 ms
      final packet = <int>[0x16, 84, 0x00, 0x04];
      final reading = TelemetryService.parseBleHeartRatePacket(packet);
      expect(reading, isNotNull);
      expect(reading!.heartRate, 84);
      expect(reading.sensorContactSupported, isTrue);
      expect(reading.sensorContactDetected, isTrue);
      expect(reading.energyExpendedJ, isNull);
      expect(reading.rrIntervalsMs, hasLength(1));
      expect(reading.rrIntervalsMs.first, closeTo(1000.0, 0.01));
    });

    test('parses 16-bit BPM with energy expended', () {
      // Flags: 0x09 = 0b00001001 -> uint16 BPM, energy expended present
      // BPM: 185 (0xB9, 0x00 LE)
      // Energy: 300 J (0x2C, 0x01 LE)
      final packet = <int>[0x09, 0xB9, 0x00, 0x2C, 0x01];
      final reading = TelemetryService.parseBleHeartRatePacket(packet);
      expect(reading, isNotNull);
      expect(reading!.heartRate, 185);
      expect(reading.energyExpendedJ, 300);
    });

    test('parses BLE Battery Level characteristic (0x2A19)', () {
      expect(TelemetryService.parseBleBatteryPacket(<int>[]), isNull);
      expect(TelemetryService.parseBleBatteryPacket(<int>[87]), 87);
      expect(TelemetryService.parseBleBatteryPacket(<int>[150]), 100);
    });
  });

  group('TelemetryService HTTP Ingestion, Pause & Statistics', () {
    test('pushes heart_rate and battery_level.percent to POST /api/v1/data', () async {
      Map<String, dynamic>? capturedBody;
      String? capturedPath;

      final mockClient = MockClient((http.Request request) async {
        capturedPath = request.url.path;
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 'sample-1',
            'user_id': 'u1',
            'measured_at': capturedBody!['measured_at'],
            'heart_rate': 92,
            'battery_percent': 81,
          }),
          201,
        );
      });

      final ok = await TelemetryService.instance.ingestTelemetrySample(
        heartRate: 92,
        batteryPercent: 81,
        measuredAt: 1730000000000,
        baseUrlOverride: 'https://telemetry.example.com',
        tokenOverride: 'paw_pat_test',
        client: mockClient,
      );

      expect(ok, isTrue);
      expect(capturedPath, '/api/v1/data');
      expect(capturedBody, isNotNull);
      final data = capturedBody!['data'] as Map<String, dynamic>;
      expect(data['heart_rate'], 92);
      expect((data['battery_level'] as Map<String, dynamic>)['percent'], 81);
      expect(TelemetryService.instance.stateNotifier.value.latestBpm, 92);
      expect(TelemetryService.instance.stateNotifier.value.batteryPercent, 81);
    });

    test('toggles ingestion pause and fetches 24h statistics', () async {
      final mockClient = MockClient((http.Request request) async {
        if (request.url.path == '/api/v1/data/ingestion_pause') {
          return http.Response(
            jsonEncode({'paused': request.method == 'POST'}),
            200,
          );
        }
        if (request.url.path == '/api/v1/statistics') {
          return http.Response(
            jsonEncode({
              'minimum_beats_per_minute': 60,
              'maximum_beats_per_minute': 142,
              'average_beats_per_minute': 88,
              'time_range': '24h',
              'ACTIVE_TIME_SECONDS': 1800,
              'CALORIES_BURNED': 210,
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final pausedOk = await TelemetryService.instance.setIngestionPaused(
        true,
        baseUrlOverride: 'https://telemetry.example.com',
        tokenOverride: 'paw_pat_test',
        client: mockClient,
      );
      expect(pausedOk, isTrue);
      expect(TelemetryService.instance.stateNotifier.value.ingestionPaused, isTrue);

      final stats = await TelemetryService.instance.fetchStatistics(
        timeRange: '24h',
        baseUrlOverride: 'https://telemetry.example.com',
        tokenOverride: 'paw_pat_test',
        client: mockClient,
      );
      expect(stats, isNotNull);
      expect(stats!['maximum_beats_per_minute'], 142);
      expect(stats['CALORIES_BURNED'], 210);
    });

    test('fetches daily heart rate history and approves 6-digit watch pairing code', () async {
      final mockClient = MockClient((http.Request request) async {
        if (request.url.path == '/api/v1/statistics/daily') {
          return http.Response(
            jsonEncode({
              'days': [
                {
                  'date': '2026-05-01',
                  'min_bpm': 58,
                  'avg_bpm': 76.5,
                  'max_bpm': 142,
                  'resting_bpm': 60,
                  'sample_count': 240,
                  'zone_resting_min': 40.0,
                  'zone_light_min': 12.5,
                  'zone_cardio_min': 6.0,
                  'zone_peak_min': 1.5,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/watch/pair/approve') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['code'] == '123456') {
            return http.Response(jsonEncode({'status': 'approved'}), 200);
          }
          return http.Response('Invalid code', 404);
        }
        return http.Response('Not Found', 404);
      });

      final daily = await TelemetryService.instance.fetchDailyHistory(
        days: 30,
        baseUrlOverride: 'https://telemetry.example.com',
        tokenOverride: 'paw_pat_test',
        client: mockClient,
      );
      expect(daily, hasLength(1));
      expect(daily.first.date, '2026-05-01');
      expect(daily.first.restingBpm, 60);
      expect(daily.first.zoneCardioMin, 6.0);

      final badCode = await TelemetryService.instance.approveWatchPairingCode(
        '12',
        baseUrlOverride: 'https://telemetry.example.com',
        tokenOverride: 'paw_pat_test',
        client: mockClient,
      );
      expect(badCode.ok, isFalse);

      final goodCode = await TelemetryService.instance.approveWatchPairingCode(
        '123456',
        baseUrlOverride: 'https://telemetry.example.com',
        tokenOverride: 'paw_pat_test',
        client: mockClient,
      );
      expect(goodCode.ok, isTrue);
    });
  });
}
