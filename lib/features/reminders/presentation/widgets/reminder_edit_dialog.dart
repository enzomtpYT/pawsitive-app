import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/localization/l10n_context.dart';
import '../../domain/models/reminder.dart';

class ReminderEditDialog extends StatefulWidget {
  final Reminder? reminder;
  final ValueChanged<Reminder> onSave;

  const ReminderEditDialog({
    super.key,
    this.reminder,
    required this.onSave,
  });

  static Future<void> show({
    required BuildContext context,
    Reminder? reminder,
    required ValueChanged<Reminder> onSave,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReminderEditDialog(
        reminder: reminder,
        onSave: onSave,
      ),
    );
  }

  @override
  State<ReminderEditDialog> createState() => _ReminderEditDialogState();
}

class _ReminderEditDialogState extends State<ReminderEditDialog> {
  late TimeOfDay _selectedTime;
  late TextEditingController _messageController;
  late Set<int> _selectedDays;
  late bool _skipIfLogged;
  bool _initializedDefaultMsg = false;

  @override
  void initState() {
    super.initState();
    if (widget.reminder != null) {
      _selectedTime = TimeOfDay(
        hour: widget.reminder!.hour,
        minute: widget.reminder!.minute,
      );
      _messageController =
          TextEditingController(text: widget.reminder!.effectiveMessage);
      _selectedDays =
          Set<int>.from(Reminder.normalizeDays(widget.reminder!.days));
      _skipIfLogged = widget.reminder!.skipIfLogged;
    } else {
      _selectedTime = const TimeOfDay(hour: 20, minute: 0);
      _messageController = TextEditingController();
      _selectedDays = Set<int>.from(Reminder.allDays);
      _skipIfLogged = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedDefaultMsg && widget.reminder == null) {
      _initializedDefaultMsg = true;
      _messageController.text = context.l10n.setBReminderDefaultMsg;
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );

    if (picked != null) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  String _formatTime(BuildContext context, TimeOfDay time) {
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    return MaterialLocalizations.of(context).formatTimeOfDay(
      time,
      alwaysUse24HourFormat: use24h,
    );
  }

  void _submit() {
    final rawText = _messageController.text.trim();
    final message = rawText.isEmpty ? Reminder.defaultMessage : rawText;

    final days = Reminder.normalizeDays(_selectedDays.toList());
    final reminder = (widget.reminder != null)
        ? widget.reminder!.copyWith(
            hour: _selectedTime.hour,
            minute: _selectedTime.minute,
            message: message,
            days: days,
            skipIfLogged: _skipIfLogged,
          )
        : Reminder(
            id: const Uuid().v4(),
            hour: _selectedTime.hour,
            minute: _selectedTime.minute,
            message: message,
            isEnabled: true,
            days: days,
            skipIfLogged: _skipIfLogged,
          );

    widget.onSave(reminder);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.reminder != null;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEditing
                      ? context.l10n.setBEditDailyReminder
                      : context.l10n.setBNewDailyReminder,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),

                // Time Selector Card
                InkWell(
                  onTap: _pickTime,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.access_time_filled_rounded,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.setBReminderTime,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatTime(context, _selectedTime),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _pickTime,
                          icon:
                              const Icon(Icons.edit_calendar_rounded, size: 18),
                          label: Text(context.l10n.setBChange),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Repeat Days (ISO 1=Mon..7=Sun)
                Text(
                  context.l10n.setBRepeatDays,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    (isoDay: 1, short: context.l10n.setBWeekdayInitialMon),
                    (isoDay: 2, short: context.l10n.setBWeekdayInitialTue),
                    (isoDay: 3, short: context.l10n.setBWeekdayInitialWed),
                    (isoDay: 4, short: context.l10n.setBWeekdayInitialThu),
                    (isoDay: 5, short: context.l10n.setBWeekdayInitialFri),
                    (isoDay: 6, short: context.l10n.setBWeekdayInitialSat),
                    (isoDay: 7, short: context.l10n.setBWeekdayInitialSun),
                  ].map((day) {
                    final selected = _selectedDays.contains(day.isoDay);
                    return FilterChip(
                      label: Text(
                        day.short,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      selected: selected,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      onSelected: (on) {
                        setState(() {
                          if (on) {
                            _selectedDays.add(day.isoDay);
                          } else if (_selectedDays.length > 1) {
                            _selectedDays.remove(day.isoDay);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.l10n.setBSkipIfLoggedTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    context.l10n.setBSkipIfLoggedSubtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: _skipIfLogged,
                  onChanged: (val) => setState(() => _skipIfLogged = val),
                ),
                const SizedBox(height: 16),

                // Message text field
                Text(
                  context.l10n.setBNotificationMessage,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _messageController,
                  decoration: InputDecoration(
                    hintText: context.l10n.setBReminderDefaultMsg,
                    prefixIcon: const Icon(Icons.edit_note_rounded),
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () => _messageController.clear(),
                    ),
                  ),
                  maxLines: 2,
                  minLines: 1,
                ),
                const SizedBox(height: 12),

                // Quick presets
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    context.l10n.setBReminderDefaultMsg,
                    context.l10n.setBReminderPreset2,
                    context.l10n.setBReminderPreset3,
                    context.l10n.setBReminderPreset4,
                  ].map((preset) {
                    return ActionChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text(
                        preset,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _messageController.text = preset;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(context.l10n.cancel),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _submit,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(isEditing
                            ? context.l10n.setBSaveChanges
                            : context.l10n.setBAddReminder),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
