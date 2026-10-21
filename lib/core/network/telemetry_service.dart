import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:http/http.dart' as http;
import 'sync_service.dart';

class BleHeartRateReading {
  final int heartRate;
  final bool sensorContactSupported;
  final bool sensorContactDetected;
  final int? energyExpendedJ;
  final List<double> rrIntervalsMs;

  const BleHeartRateReading({
    required this.heartRate,
    this.sensorContactSupported = false,
    this.sensorContactDetected = false,
    this.energyExpendedJ,
    this.rrIntervalsMs = const [],
  });
}

class TelemetryState {
  final int? latestBpm;
  final int? batteryPercent;
  final bool bleStreaming;
  final bool isScanning;
  final bool ingestionPaused;
  final String? deviceName;
  final String? deviceId;
  final String statusMessage;

  const TelemetryState({
    this.latestBpm,
    this.batteryPercent,
    this.bleStreaming = false,
    this.isScanning = false,
    this.ingestionPaused = false,
    this.deviceName,
    this.deviceId,
    this.statusMessage = 'Idle — Ready to stream heart rate & battery telemetry',
  });

  TelemetryState copyWith({
    int? latestBpm,
    int? batteryPercent,
    bool? bleStreaming,
    bool? isScanning,
    bool? ingestionPaused,
    String? deviceName,
    String? deviceId,
    String? statusMessage,
  }) {
    return TelemetryState(
      latestBpm: latestBpm ?? this.latestBpm,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      bleStreaming: bleStreaming ?? this.bleStreaming,
      isScanning: isScanning ?? this.isScanning,
      ingestionPaused: ingestionPaused ?? this.ingestionPaused,
      deviceName: deviceName ?? this.deviceName,
      deviceId: deviceId ?? this.deviceId,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}

class TelemetryService {
  static final TelemetryService instance = TelemetryService();

  static final Guid heartRateServiceUuid = Guid('180d');
  static final Guid heartRateMeasurementCharUuid = Guid('2a37');
  static final Guid batteryServiceUuid = Guid('180f');
  static final Guid batteryLevelCharUuid = Guid('2a19');

  final SyncService _syncService = SyncService.instance;
  final ValueNotifier<TelemetryState> stateNotifier =
      ValueNotifier<TelemetryState>(const TelemetryState());

  BluetoothDevice? _connectedDevice;
  StreamSubscription<List<int>>? _hrSubscription;
  StreamSubscription<List<int>>? _batterySubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;
  StreamSubscription<bool>? _isScanningSubscription;

  TelemetryService() {
    try {
      _isScanningSubscription = FlutterBluePlus.isScanning.listen((scanning) {
        stateNotifier.value = stateNotifier.value.copyWith(isScanning: scanning);
      });
    } catch (_) {
      // Ignored in test environment where FlutterBluePlus is unmocked
    }
  }

  /// Parses a Bluetooth LE GATT Heart Rate Measurement (0x2A37) byte array.
  /// Specification:
  /// - Byte 0 (Flags):
  ///   - Bit 0: Heart Rate Value Format (0 = UINT8, 1 = UINT16 LE)
  ///   - Bits 1..2: Sensor Contact Status
  ///   - Bit 3: Energy Expended Status (1 = UINT16 LE present)
  ///   - Bit 4: RR-Interval Status (1 = one or more UINT16 LE 1/1024s values present)
  static BleHeartRateReading? parseBleHeartRatePacket(List<int> bytes) {
    if (bytes.length < 2) {
      return null;
    }

    final flags = bytes[0] & 0xFF;
    final isUint16 = (flags & 0x01) != 0;
    final contactBits = (flags >> 1) & 0x03;
    final contactSupported = (contactBits & 0x02) != 0;
    final contactDetected = contactBits == 0x03;
    final hasEnergyExpended = (flags & 0x08) != 0;
    final hasRrIntervals = (flags & 0x10) != 0;

    int offset = 1;
    int bpm;
    if (isUint16) {
      if (bytes.length < offset + 2) return null;
      bpm = (bytes[offset] & 0xFF) | ((bytes[offset + 1] & 0xFF) << 8);
      offset += 2;
    } else {
      bpm = bytes[offset] & 0xFF;
      offset += 1;
    }

    int? energyExpended;
    if (hasEnergyExpended) {
      if (bytes.length < offset + 2) return null;
      energyExpended =
          (bytes[offset] & 0xFF) | ((bytes[offset + 1] & 0xFF) << 8);
      offset += 2;
    }

    final rrIntervals = <double>[];
    if (hasRrIntervals) {
      while (offset + 1 < bytes.length) {
        final rawRr =
            (bytes[offset] & 0xFF) | ((bytes[offset + 1] & 0xFF) << 8);
        rrIntervals.add((rawRr / 1024.0) * 1000.0);
        offset += 2;
      }
    }

    return BleHeartRateReading(
      heartRate: bpm,
      sensorContactSupported: contactSupported,
      sensorContactDetected: contactDetected,
      energyExpendedJ: energyExpended,
      rrIntervalsMs: rrIntervals,
    );
  }

  /// Parses a Bluetooth LE GATT Battery Level (0x2A19) characteristic payload.
  static int? parseBleBatteryPacket(List<int> bytes) {
    if (bytes.isEmpty) return null;
    final pct = bytes[0] & 0xFF;
    return pct.clamp(0, 100);
  }

  static String _resolveRootUrl(String rawBaseUrl) {
    var trimmed = rawBaseUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.endsWith('/api/v1')) {
      return trimmed.substring(0, trimmed.length - 7);
    }
    return trimmed;
  }

  /// Pushes a live heart rate and optional battery level reading to `POST /api/v1/data`.
  Future<bool> ingestTelemetrySample({
    required int heartRate,
    int? batteryPercent,
    int? measuredAt,
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return false;
    }

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    final ts = measuredAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;

    try {
      final dataMap = <String, dynamic>{
        'heart_rate': heartRate,
      };
      if (batteryPercent != null) {
        dataMap['battery_level'] = {'percent': batteryPercent.clamp(0, 100)};
      }

      final res = await httpClient
          .post(
            Uri.parse('$rootUrl/api/v1/data'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${token.trim()}',
            },
            body: jsonEncode({
              'measured_at': ts,
              'data': dataMap,
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode == 200 || res.statusCode == 201) {
        stateNotifier.value = stateNotifier.value.copyWith(
          latestBpm: heartRate,
          batteryPercent: batteryPercent ?? stateNotifier.value.batteryPercent,
          statusMessage: 'Pushed $heartRate BPM to server',
        );
        return true;
      }
      if (res.statusCode == 423) {
        stateNotifier.value = stateNotifier.value.copyWith(
          ingestionPaused: true,
          statusMessage: 'Server telemetry ingestion is paused (HTTP 423)',
        );
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      if (shouldClose) {
        httpClient.close();
      }
    }
  }

  /// Toggles server-side telemetry ingestion pause (`POST` or `DELETE /api/v1/data/ingestion_pause`).
  Future<bool> setIngestionPaused(
    bool paused, {
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return false;
    }

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    final uri = Uri.parse('$rootUrl/api/v1/data/ingestion_pause');
    final headers = {
      'Authorization': 'Bearer ${token.trim()}',
      if (paused) 'Content-Type': 'application/json',
    };

    try {
      final res = paused
          ? await httpClient
              .post(
                uri,
                headers: headers,
                body: jsonEncode({'duration_seconds': 3600}),
              )
              .timeout(const Duration(seconds: 8))
          : await httpClient
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        stateNotifier.value = stateNotifier.value.copyWith(
          ingestionPaused: paused,
          statusMessage: paused
              ? 'Telemetry ingestion paused'
              : 'Telemetry ingestion resumed',
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      if (shouldClose) {
        httpClient.close();
      }
    }
  }

  /// Fetches server telemetry statistics (`24h`, `7d`, `30d`) from `GET /api/v1/statistics`.
  Future<Map<String, dynamic>?> fetchStatistics({
    String timeRange = '24h',
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return null;
    }

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;

    try {
      final res = await httpClient
          .get(
            Uri.parse('$rootUrl/api/v1/statistics?time_range=$timeRange'),
            headers: {'Authorization': 'Bearer ${token.trim()}'},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (shouldClose) {
        httpClient.close();
      }
    }
  }

  /// Scans for Bluetooth LE devices.
  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  Future<void> startScan({Duration timeout = const Duration(seconds: 15)}) async {
    try {
      if (await FlutterBluePlus.isSupported == false) {
        stateNotifier.value = stateNotifier.value.copyWith(
          statusMessage: 'Bluetooth LE is not supported on this device',
        );
        return;
      }

      stateNotifier.value = stateNotifier.value.copyWith(
        isScanning: true,
        statusMessage: 'Scanning for Heart Rate monitors...',
      );

      await FlutterBluePlus.startScan(
        timeout: timeout,
        androidUsesFineLocation: false,
      );
    } catch (e) {
      stateNotifier.value = stateNotifier.value.copyWith(
        isScanning: false,
        statusMessage: 'Failed to start BLE scan: $e',
      );
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
      stateNotifier.value = stateNotifier.value.copyWith(isScanning: false);
    } catch (_) {}
  }

  /// Connects to a selected BLE Device and subscribes to Heart Rate (0x180D) and Battery (0x180F).
  Future<bool> connectToBleDevice(BluetoothDevice device) async {
    await stopScan();
    await disconnectBleDevice();

    final name = device.platformName.isNotEmpty
        ? device.platformName
        : (device.advName.isNotEmpty ? device.advName : 'Heart Rate Monitor');

    stateNotifier.value = stateNotifier.value.copyWith(
      deviceName: name,
      deviceId: device.remoteId.str,
      statusMessage: 'Connecting to $name...',
    );

    try {
      await device.connect(license: License.nonprofit, timeout: const Duration(seconds: 12), autoConnect: false);
      _connectedDevice = device;

      _connectionSubscription = device.connectionState.listen((connectionState) {
        if (connectionState == BluetoothConnectionState.disconnected) {
          stateNotifier.value = stateNotifier.value.copyWith(
            bleStreaming: false,
            statusMessage: 'Disconnected from $name',
          );
          _cleanupSubscriptions();
        }
      });

      final services = await device.discoverServices();
      BluetoothCharacteristic? hrChar;
      BluetoothCharacteristic? batChar;

      for (final s in services) {
        if (s.uuid == heartRateServiceUuid) {
          for (final c in s.characteristics) {
            if (c.uuid == heartRateMeasurementCharUuid) {
              hrChar = c;
            }
          }
        } else if (s.uuid == batteryServiceUuid) {
          for (final c in s.characteristics) {
            if (c.uuid == batteryLevelCharUuid) {
              batChar = c;
            }
          }
        }
      }

      if (hrChar == null) {
        stateNotifier.value = stateNotifier.value.copyWith(
          bleStreaming: false,
          statusMessage: '$name does not expose Heart Rate Service (0x180D)',
        );
        return false;
      }

      // Read initial battery if present
      if (batChar != null) {
        try {
          if (batChar.properties.read) {
            final val = await batChar.read();
            final bat = parseBleBatteryPacket(val);
            if (bat != null) {
              stateNotifier.value = stateNotifier.value.copyWith(batteryPercent: bat);
            }
          }
          if (batChar.properties.notify) {
            await batChar.setNotifyValue(true);
            _batterySubscription = batChar.onValueReceived.listen((bytes) {
              final bat = parseBleBatteryPacket(bytes);
              if (bat != null) {
                stateNotifier.value = stateNotifier.value.copyWith(batteryPercent: bat);
              }
            });
          }
        } catch (_) {}
      }

      // Subscribe to Heart Rate notifications
      await hrChar.setNotifyValue(true);
      _hrSubscription = hrChar.onValueReceived.listen((bytes) {
        final reading = parseBleHeartRatePacket(bytes);
        if (reading != null && reading.heartRate >= 25 && reading.heartRate <= 255) {
          stateNotifier.value = stateNotifier.value.copyWith(
            latestBpm: reading.heartRate,
            bleStreaming: true,
            statusMessage: 'Streaming ${reading.heartRate} BPM from $name',
          );
          unawaited(ingestTelemetrySample(
            heartRate: reading.heartRate,
            batteryPercent: stateNotifier.value.batteryPercent,
          ));
        }
      });

      stateNotifier.value = stateNotifier.value.copyWith(
        bleStreaming: true,
        deviceName: name,
        deviceId: device.remoteId.str,
        statusMessage: 'Connected to $name — Streaming 0x180D GATT',
      );
      return true;
    } catch (e) {
      await disconnectBleDevice();
      stateNotifier.value = stateNotifier.value.copyWith(
        bleStreaming: false,
        statusMessage: 'Connection failed: $e',
      );
      return false;
    }
  }

  void dispose() {
    _isScanningSubscription?.cancel();
    _isScanningSubscription = null;
    _cleanupSubscriptions();
  }

  void _cleanupSubscriptions() {
    _hrSubscription?.cancel();
    _hrSubscription = null;
    _batterySubscription?.cancel();
    _batterySubscription = null;
    _connectionSubscription?.cancel();
    _connectionSubscription = null;
    _connectedDevice = null;
  }

  Future<void> disconnectBleDevice() async {
    _cleanupSubscriptions();
    if (_connectedDevice != null) {
      try {
        await _connectedDevice!.disconnect();
      } catch (_) {}
      _connectedDevice = null;
    }
    stateNotifier.value = stateNotifier.value.copyWith(
      bleStreaming: false,
      statusMessage: 'BLE Heart Rate monitor disconnected',
    );
  }
}
