import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../core/crypto/e2ee_service.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../core/media/audio_memo_service.dart';
import '../../../../core/network/sync_service.dart';
import '../../domain/models/day_entry.dart';

class VoiceMemosCard extends StatefulWidget {
  final List<AudioAttachment> audioNotes;
  final String? entryId;
  final ValueChanged<List<AudioAttachment>> onAudioNotesChanged;
  final bool readOnly;

  const VoiceMemosCard({
    super.key,
    required this.audioNotes,
    this.entryId,
    required this.onAudioNotesChanged,
    this.readOnly = false,
  });

  @override
  State<VoiceMemosCard> createState() => _VoiceMemosCardState();
}

class _VoiceMemosCardState extends State<VoiceMemosCard> {
  final AudioMemoService _audioService = AudioMemoService.instance;
  bool _isRecording = false;
  int _elapsedSeconds = 0;
  Timer? _recordTimer;

  @override
  void dispose() {
    _recordTimer?.cancel();
    if (_isRecording) {
      unawaited(_audioService.stopRecording());
    }
    super.dispose();
  }

  String _formatDuration(int ms) {
    final totalSec = (ms / 1000).round().clamp(0, 86400);
    final min = totalSec ~/ 60;
    final sec = totalSec % 60;
    return '$min:${sec.toString().padLeft(2, '0')}';
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      _recordTimer?.cancel();
      final attachment = await _audioService.stopRecording();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _elapsedSeconds = 0;
      });
      if (attachment != null) {
        AudioAttachment finalAttachment = attachment;
        // Opportunistically upload (encrypted if E2EE unlocked, refused if locked)
        if (attachment.localPath != null &&
            E2eeService.instance.status != VaultStatus.locked) {
          final remoteUrl = await SyncService.instance.uploadEntryAudio(
            File(attachment.localPath!),
            entryId: widget.entryId,
            durationMs: attachment.durationMs,
          );
          if (remoteUrl != null && remoteUrl.isNotEmpty) {
            finalAttachment = attachment.copyWith(url: remoteUrl);
          }
        }
        final updated = List<AudioAttachment>.from(widget.audioNotes)
          ..add(finalAttachment);
        widget.onAudioNotesChanged(updated);
      }
    } else {
      final started = await _audioService.startRecording();
      if (!mounted) return;
      if (!started) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.entryMicUnavailable),
          ),
        );
        return;
      }
      setState(() {
        _isRecording = true;
        _elapsedSeconds = 0;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _isRecording) {
          setState(() => _elapsedSeconds++);
        }
      });
    }
  }

  Future<void> _togglePlay(AudioAttachment memo) async {
    if (_audioService.playingAttachmentId == memo.id) {
      await _audioService.stopPlayback();
      return;
    }
    final ok = await _audioService.playAttachment(memo);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.entryAudioPlayError),
        ),
      );
    }
  }

  Future<void> _deleteMemo(AudioAttachment memo) async {
    await _audioService.deleteAttachment(memo);
    final updated = widget.audioNotes.where((a) => a.id != memo.id).toList();
    widget.onAudioNotesChanged(updated);
  }

  Future<void> _editTranscript(AudioAttachment memo) async {
    final l10n = context.l10n;
    final controller = TextEditingController(text: memo.transcript ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.entryMemoTranscriptTitle),
        content: TextField(
          controller: controller,
          maxLines: 4,
          autofocus: true,
          decoration: InputDecoration(
            hintText: l10n.entryMemoTranscriptHint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved != null) {
      final updated = widget.audioNotes.map((a) {
        if (a.id != memo.id) return a;
        return AudioAttachment(
          id: a.id,
          durationMs: a.durationMs,
          transcript: saved.isEmpty ? null : saved,
          mimeType: a.mimeType,
          url: a.url,
          localPath: a.localPath,
          createdAt: a.createdAt,
        );
      }).toList();
      widget.onAudioNotesChanged(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final e2eeActive = E2eeService.instance.status != VaultStatus.off;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.mic_rounded, size: 18, color: scheme.primary),
                    const SizedBox(width: 6),
                    Text(
                      l10n.entryVoiceMemosTitle,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (e2eeActive) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.lock_rounded, size: 13, color: scheme.primary),
                    ],
                  ],
                ),
                if (!widget.readOnly)
                  FilledButton.tonalIcon(
                    onPressed: _toggleRecording,
                    icon: Icon(
                      _isRecording
                          ? Icons.stop_rounded
                          : Icons.fiber_manual_record_rounded,
                      size: 16,
                      color: _isRecording ? scheme.error : scheme.primary,
                    ),
                    label: Text(
                      _isRecording
                          ? l10n.entryStopWithDuration(
                              _formatDuration(_elapsedSeconds * 1000))
                          : l10n.entryRecordButton,
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                    ),
                  ),
              ],
            ),
            if (widget.audioNotes.isEmpty) ...[
              const SizedBox(height: 6),
              Text(
                _isRecording ? l10n.entryRecordingMemo : l10n.entryNoVoiceMemos,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ] else ...[
              const SizedBox(height: 8),
              ValueListenableBuilder<String?>(
                valueListenable: _audioService.playingIdNotifier,
                builder: (context, playingId, _) {
                  return Column(
                    children: widget.audioNotes.map((memo) {
                      final isPlaying = playingId == memo.id;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            IconButton.filledTonal(
                              icon: Icon(
                                isPlaying
                                    ? Icons.stop_rounded
                                    : Icons.play_arrow_rounded,
                                size: 18,
                              ),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                  minWidth: 34, minHeight: 34),
                              tooltip: isPlaying
                                  ? l10n.entryStopPlaybackTooltip
                                  : l10n.entryPlayMemoTooltip,
                              onPressed: () => _togglePlay(memo),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.entryAudioMemoWithDuration(
                                      _formatDuration(memo.durationMs),
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (memo.transcript != null &&
                                      memo.transcript!.trim().isNotEmpty)
                                    Text(
                                      memo.transcript!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (!widget.readOnly) ...[
                              IconButton(
                                icon: const Icon(Icons.notes_rounded, size: 18),
                                visualDensity: VisualDensity.compact,
                                tooltip: l10n.entryEditTranscriptTooltip,
                                onPressed: () => _editTranscript(memo),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: scheme.error,
                                ),
                                visualDensity: VisualDensity.compact,
                                tooltip: l10n.entryDeleteMemoTooltip,
                                onPressed: () => _deleteMemo(memo),
                              ),
                            ],
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
