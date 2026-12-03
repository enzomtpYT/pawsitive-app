import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../features/entry/domain/models/day_entry.dart';
import '../crypto/e2ee_service.dart';
import '../network/sync_service.dart';
import '../security/biometric_service.dart';
import '../security/media_path_guard.dart';

class AudioRecordingResult {
  final String path;
  final int durationMs;

  const AudioRecordingResult({
    required this.path,
    required this.durationMs,
  });
}

abstract class AudioMemoAdapter {
  Future<bool> requestAudioPermission();
  Future<bool> startRecording(String outputPath);
  Future<AudioRecordingResult?> stopRecording();
  Future<bool> playAudio(String path);
  Future<void> stopPlayback();
  Future<bool> isSpeechAvailable();
  Future<bool> startSpeechToText();
  Future<void> stopSpeechToText();
  void setCallbacks({
    VoidCallback? onPlaybackCompleted,
    void Function(String text, bool isFinal)? onSpeechResult,
    void Function(int code)? onSpeechError,
  });
}

class MethodChannelAudioMemoAdapter implements AudioMemoAdapter {
  static const MethodChannel _channel =
      MethodChannel('com.enzomtp.pawsitive/audio');

  VoidCallback? _onPlaybackCompleted;
  void Function(String text, bool isFinal)? _onSpeechResult;
  void Function(int code)? _onSpeechError;
  bool _handlerInstalled = false;

  void _ensureHandler() {
    if (_handlerInstalled) return;
    _handlerInstalled = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onPlaybackCompleted':
          _onPlaybackCompleted?.call();
          break;
        case 'onSpeechResult':
          final args = call.arguments;
          if (args is Map) {
            final text = (args['text'] as String?) ?? '';
            final isFinal = args['isFinal'] == true;
            _onSpeechResult?.call(text, isFinal);
          }
          break;
        case 'onSpeechError':
          final code = (call.arguments as num?)?.toInt() ?? -1;
          _onSpeechError?.call(code);
          break;
      }
    });
  }

  @override
  void setCallbacks({
    VoidCallback? onPlaybackCompleted,
    void Function(String text, bool isFinal)? onSpeechResult,
    void Function(int code)? onSpeechError,
  }) {
    _ensureHandler();
    _onPlaybackCompleted = onPlaybackCompleted;
    _onSpeechResult = onSpeechResult;
    _onSpeechError = onSpeechError;
  }

  @override
  Future<bool> requestAudioPermission() async {
    try {
      return await BiometricService.instance.runWithLockSuppressed(
        () async =>
            (await _channel.invokeMethod<bool>('requestAudioPermission')) ?? false,
      );
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> startRecording(String outputPath) async {
    _ensureHandler();
    try {
      return (await _channel.invokeMethod<bool>(
            'startRecording',
            {'outputPath': outputPath},
          )) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<AudioRecordingResult?> stopRecording() async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>('stopRecording');
      if (raw == null) return null;
      final path = (raw['path'] as String?) ?? '';
      final durationMs = (raw['durationMs'] as num?)?.toInt() ?? 0;
      if (path.isEmpty) return null;
      return AudioRecordingResult(path: path, durationMs: durationMs);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> playAudio(String path) async {
    _ensureHandler();
    try {
      return (await _channel.invokeMethod<bool>('playAudio', {'path': path})) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> stopPlayback() async {
    try {
      await _channel.invokeMethod<void>('stopPlayback');
    } on MissingPluginException {
      // Ignored on unsupported platforms
    } on PlatformException {
      // Ignored on playback stop error
    }
  }

  @override
  Future<bool> isSpeechAvailable() async {
    try {
      return (await _channel.invokeMethod<bool>('isSpeechAvailable')) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> startSpeechToText() async {
    _ensureHandler();
    try {
      return (await _channel.invokeMethod<bool>('startSpeechToText')) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> stopSpeechToText() async {
    try {
      await _channel.invokeMethod<void>('stopSpeechToText');
    } on MissingPluginException {
      // Ignored on unsupported platforms
    } on PlatformException {
      // Ignored on stop error
    }
  }
}

class AudioMemoService {
  static final AudioMemoService instance = AudioMemoService();

  AudioMemoAdapter adapter;
  bool _isRecording = false;
  String? _playingAttachmentId;
  File? _tempPlaybackFile;
  final ValueNotifier<String?> playingIdNotifier = ValueNotifier<String?>(null);

  AudioMemoService({AudioMemoAdapter? adapter})
      : adapter = adapter ?? MethodChannelAudioMemoAdapter();

  bool get isRecording => _isRecording;
  String? get playingAttachmentId => _playingAttachmentId;

  Future<bool> requestPermission() => adapter.requestAudioPermission();

  /// Begins recording a compact M4A/AAC voice memo strictly confined inside `<appDocs>/entry_audio/`.
  Future<bool> startRecording({String? entryAudioDirOverride}) async {
    final granted = await adapter.requestAudioPermission();
    if (!granted) return false;

    final dir = await MediaPathGuard.ensureEntryAudioDir(
      overrideDirPath: entryAudioDirOverride,
    );
    final fileName = '${const Uuid().v4()}.m4a';
    final outPath = p.join(dir.path, fileName);
    if (!MediaPathGuard.isPathWithinEntryAudio(outPath, dir.path)) {
      return false;
    }

    await stopPlayback();
    final started = await adapter.startRecording(outPath);
    _isRecording = started;
    return started;
  }

  /// Stops recording and returns an [AudioAttachment] pointing to the confined local file.
  Future<AudioAttachment?> stopRecording({String? entryAudioDirOverride}) async {
    if (!_isRecording) return null;
    _isRecording = false;
    final res = await adapter.stopRecording();
    if (res == null || res.path.isEmpty) return null;

    final audioDirPath = await MediaPathGuard.resolveEntryAudioDirPath(
      overrideDirPath: entryAudioDirOverride,
    );
    if (audioDirPath == null ||
        !MediaPathGuard.isPathWithinEntryAudio(res.path, audioDirPath)) {
      return null;
    }

    return AudioAttachment(
      durationMs: res.durationMs,
      mimeType: 'audio/mp4',
      localPath: p.canonicalize(res.path),
    );
  }

  /// Plays a local or remote (Bearer-authenticated + `PAW1`-decrypted) audio memo.
  Future<bool> playAttachment(
    AudioAttachment attachment, {
    String? entryAudioDirOverride,
    http.Client? client,
  }) async {
    await stopPlayback();

    adapter.setCallbacks(
      onPlaybackCompleted: () {
        _playingAttachmentId = null;
        playingIdNotifier.value = null;
        _cleanupTempPlaybackFile();
      },
    );

    String? playablePath;
    final audioDirPath = await MediaPathGuard.resolveEntryAudioDirPath(
      overrideDirPath: entryAudioDirOverride,
    );

    if (attachment.localPath != null &&
        attachment.localPath!.isNotEmpty &&
        audioDirPath != null &&
        MediaPathGuard.isPathWithinEntryAudio(attachment.localPath!, audioDirPath)) {
      final localFile = File(p.canonicalize(attachment.localPath!));
      if (await localFile.exists()) {
        final rawBytes = await localFile.readAsBytes();
        if (E2eeService.isBinaryEncrypted(rawBytes)) {
          final plain = await E2eeService.instance.decryptBinaryBytes(rawBytes);
          playablePath = await _writeTempPlaybackFile(attachment.id, plain);
        } else {
          playablePath = localFile.path;
        }
      }
    }

    if (playablePath == null && attachment.url != null && attachment.url!.isNotEmpty) {
      final bytes = await SyncService.instance.downloadAudioBytes(
        attachment.url!,
        client: client,
      );
      if (bytes != null && bytes.isNotEmpty) {
        playablePath = await _writeTempPlaybackFile(attachment.id, bytes);
      }
    }

    if (playablePath == null) return false;

    final started = await adapter.playAudio(playablePath);
    if (started) {
      _playingAttachmentId = attachment.id;
      playingIdNotifier.value = attachment.id;
    } else {
      _cleanupTempPlaybackFile();
    }
    return started;
  }

  Future<void> stopPlayback() async {
    await adapter.stopPlayback();
    _playingAttachmentId = null;
    playingIdNotifier.value = null;
    _cleanupTempPlaybackFile();
  }

  /// Deletes both the confined local file and any remote audio blob (`DELETE /api/v1/media/audio/{id}`).
  Future<void> deleteAttachment(
    AudioAttachment attachment, {
    String? entryAudioDirOverride,
    http.Client? client,
  }) async {
    if (_playingAttachmentId == attachment.id) {
      await stopPlayback();
    }

    final audioDirPath = await MediaPathGuard.resolveEntryAudioDirPath(
      overrideDirPath: entryAudioDirOverride,
    );
    if (attachment.localPath != null &&
        attachment.localPath!.isNotEmpty &&
        audioDirPath != null &&
        MediaPathGuard.isPathWithinEntryAudio(attachment.localPath!, audioDirPath)) {
      final file = File(p.canonicalize(attachment.localPath!));
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {
          // Best-effort cleanup
        }
      }
    }

    if (attachment.url != null && attachment.url!.isNotEmpty) {
      await SyncService.instance.deleteRemoteAudio(attachment.url!, client: client);
    }
  }

  Future<bool> isSpeechAvailable() => adapter.isSpeechAvailable();

  Future<bool> startDictation({
    required void Function(String text, bool isFinal) onResult,
    void Function(int code)? onError,
  }) async {
    final granted = await adapter.requestAudioPermission();
    if (!granted) return false;
    adapter.setCallbacks(
      onPlaybackCompleted: () {
        _playingAttachmentId = null;
        playingIdNotifier.value = null;
        _cleanupTempPlaybackFile();
      },
      onSpeechResult: onResult,
      onSpeechError: onError,
    );
    return adapter.startSpeechToText();
  }

  Future<void> stopDictation() => adapter.stopSpeechToText();

  Future<String> _writeTempPlaybackFile(String id, Uint8List bytes) async {
    final safeId = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    Directory tempDir;
    try {
      tempDir = await getTemporaryDirectory();
    } catch (_) {
      tempDir = Directory.systemTemp;
    }
    final tempFile = File(p.join(tempDir.path, 'paw_audio_$safeId.m4a'));
    await tempFile.writeAsBytes(bytes, flush: true);
    _tempPlaybackFile = tempFile;
    return tempFile.path;
  }

  void _cleanupTempPlaybackFile() {
    final f = _tempPlaybackFile;
    _tempPlaybackFile = null;
    if (f != null && f.existsSync()) {
      try {
        f.deleteSync();
      } catch (_) {
        // Best-effort temp cleanup
      }
    }
  }
}
