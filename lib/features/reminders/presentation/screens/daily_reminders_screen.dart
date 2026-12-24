import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/localization/l10n_context.dart';
import '../../../../core/notifications/reminder_service.dart';
import '../../domain/models/reminder.dart';
import '../widgets/reminder_edit_dialog.dart';

class DailyRemindersScreen extends StatefulWidget {
  const DailyRemindersScreen({super.key});

  @override
  State<DailyRemindersScreen> createState() => _DailyRemindersScreenState();
}

class _DailyRemindersScreenState extends State<DailyRemindersScreen>
    with WidgetsBindingObserver {
  final ReminderService _reminderService = ReminderService.instance;
  List<Reminder> _reminders = [];
  bool _isLoading = true;
  bool? _canScheduleExact;
  bool _streakNudgeEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadReminders();
    _requestPermission();
    _checkExactAlarmStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshExactAlarmStatus();
    }
  }

  Future<void> _requestPermission() async {
    await _reminderService.requestPermissions();
  }

  Future<void> _checkExactAlarmStatus() async {
    final allowed = await _reminderService.canScheduleExactAlarms();
    if (mounted) {
      setState(() => _canScheduleExact = allowed);
    }
  }

  Future<void> _refreshExactAlarmStatus() async {
    final previous = _canScheduleExact;
    final allowed = await _reminderService.canScheduleExactAlarms();
    if (allowed && previous == false) {
      await _reminderService.rescheduleAllActive();
    }
    if (mounted) {
      setState(() => _canScheduleExact = allowed);
    }
  }

  Future<void> _enableExactAlarms() async {
    final allowed = await _reminderService.requestExactAlarmPermission();
    if (mounted) {
      setState(() => _canScheduleExact = allowed);
      if (allowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.setBExactAlarmsEnabled),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _loadReminders() async {
    final list = await _reminderService.getReminders();
    final streakNudge = await _reminderService.isStreakNudgeEnabled();
    if (mounted) {
      setState(() {
        _reminders = list;
        _streakNudgeEnabled = streakNudge;
        _isLoading = false;
      });
    }
  }

  String _formatTime(int hour, int minute) {
    final now = DateTime.now();
    final dt = DateTime(now.year, now.month, now.day, hour, minute);
    return DateFormat.jm(Localizations.localeOf(context).toLanguageTag())
        .format(dt);
  }

  Future<void> _toggleReminder(Reminder reminder, bool enabled) async {
    await _reminderService.toggleReminder(reminder.id, enabled);
    await _loadReminders();
    if (mounted) {
      final timeStr = _formatTime(reminder.hour, reminder.minute);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled
                ? context.l10n.setBReminderSetFor(timeStr)
                : context.l10n.setBReminderDisabled,
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _deleteReminder(Reminder reminder) async {
    final timeStr = _formatTime(reminder.hour, reminder.minute);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.setBDeleteReminderTitle),
        content: Text(
          ctx.l10n.setBDeleteReminderConfirm(timeStr),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: Text(ctx.l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _reminderService.deleteReminder(reminder.id);
      await _loadReminders();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.setBReminderDeleted),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _openEditDialog([Reminder? reminder]) {
    ReminderEditDialog.show(
      context: context,
      reminder: reminder,
      onSave: (saved) async {
        await _reminderService.saveReminder(saved);
        await _loadReminders();
        if (mounted) {
          final timeStr = _formatTime(saved.hour, saved.minute);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                reminder == null
                    ? context.l10n.setBReminderCreatedFor(timeStr)
                    : context.l10n.setBReminderUpdated,
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeCount = _reminders.where((r) => r.isEnabled).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.setBDailyReminders),
        actions: [
          if (kDebugMode &&
              const bool.fromEnvironment('ENABLE_DEBUG_ACTIONS',
                  defaultValue: false))
            IconButton(
              tooltip: context.l10n.setBSendTestNotification,
              icon: const Icon(Icons.notifications_active_outlined),
              onPressed: () async {
                await _reminderService.showTestNotification();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(context.l10n.setBTestNotificationSent),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditDialog(),
        icon: const Icon(Icons.notification_add_rounded),
        label: Text(context.l10n.setBAddReminder),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: 80 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                // Info Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.15),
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
                          Icons.notifications_rounded,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeCount == 0
                                  ? context.l10n.setBNoActiveReminders
                                  : context.l10n
                                      .setBActiveReminders(activeCount),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.l10n.setBRemindersInfoBody,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_canScheduleExact == false) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.tertiaryContainer
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color:
                            theme.colorScheme.tertiary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.setBPreventDelayedReminders,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.onTertiaryContainer,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.l10n.setBExactAlarmsDesc,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onTertiaryContainer
                                      .withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.tonal(
                          onPressed: _enableExactAlarms,
                          child: Text(context.l10n.setBEnable),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: SwitchListTile(
                    secondary: Icon(
                      Icons.local_fire_department_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(
                      context.l10n.setBStreakNudgeTitle,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: Text(
                      context.l10n.setBStreakNudgeSubtitle,
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: _streakNudgeEnabled,
                    onChanged: (val) async {
                      await _reminderService.setStreakNudgeEnabled(val);
                      if (mounted) setState(() => _streakNudgeEnabled = val);
                    },
                  ),
                ),
                const SizedBox(height: 16),

                // Reminders list
                if (_reminders.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_off_outlined,
                            size: 64,
                            color: theme.colorScheme.outlineVariant,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            context.l10n.setBNoRemindersConfigured,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.l10n.setBNoRemindersHint,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ..._reminders.map((reminder) {
                    final timeStr = _formatTime(reminder.hour, reminder.minute);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                          side: BorderSide(
                            color: reminder.isEnabled
                                ? theme.colorScheme.primary
                                    .withValues(alpha: 0.2)
                                : theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.4),
                          ),
                        ),
                        child: InkWell(
                          onTap: () => _openEditDialog(reminder),
                          borderRadius: BorderRadius.circular(22),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: reminder.isEnabled
                                        ? theme.colorScheme.primaryContainer
                                        : theme.colorScheme
                                            .surfaceContainerHighest,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    reminder.isEnabled
                                        ? Icons.alarm_on_rounded
                                        : Icons.alarm_off_rounded,
                                    color: reminder.isEnabled
                                        ? theme.colorScheme.onPrimaryContainer
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            timeStr,
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: reminder.isEnabled
                                                  ? theme.colorScheme.onSurface
                                                  : theme.colorScheme
                                                      .onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme
                                                  .surfaceContainerHighest,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              reminder.localizedDaysLabel(
                                                  context.l10n),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                          if (reminder.skipIfLogged) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: theme.colorScheme
                                                    .tertiaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                context.l10n.setBSmartSkip,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.colorScheme
                                                      .onTertiaryContainer,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        reminder.effectiveMessage ==
                                                Reminder.defaultMessage
                                            ? context
                                                .l10n.setBReminderDefaultMsg
                                            : reminder.effectiveMessage,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: reminder.isEnabled
                                              ? theme
                                                  .colorScheme.onSurfaceVariant
                                              : theme.colorScheme.outline,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: context.l10n.delete,
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: theme.colorScheme.error,
                                  ),
                                  onPressed: () => _deleteReminder(reminder),
                                ),
                                Switch(
                                  value: reminder.isEnabled,
                                  onChanged: (val) =>
                                      _toggleReminder(reminder, val),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
