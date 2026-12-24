import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../domain/models/mood_score.dart';
import '../../domain/models/day_entry.dart';
import 'day_cell_widget.dart';

class YearGridWidget extends StatefulWidget {
  final Map<String, DayEntry> entriesMap;
  final MoodPalette palette;
  final Function(DateTime, DayEntry?) onDayTap;
  final ScrollController? scrollController;

  const YearGridWidget({
    super.key,
    required this.entriesMap,
    required this.palette,
    required this.onDayTap,
    this.scrollController,
  });

  @override
  State<YearGridWidget> createState() => YearGridWidgetState();
}

class YearGridWidgetState extends State<YearGridWidget> {
  late final ScrollController _scrollController;
  bool _ownsController = false;

  late int _minYear;
  late int _maxYear;
  late int _totalMonths;
  late int _currentMonthIndex;
  double _lastCellSize = 44.0;

  bool _hasScrolledToInitial = false;

  static List<String> _localizedWeekdayInitials(String localeTag) {
    final fmt = DateFormat.E(localeTag);
    return List<String>.generate(7, (i) {
      final label = fmt.format(DateTime(2024, 1, 1 + i));
      return label.isNotEmpty ? label.substring(0, 1).toUpperCase() : '';
    });
  }

  /// Smoothly scrolls the continuous calendar back to today's month.
  void jumpToToday() {
    _calculateDateRange();
    _scrollToCurrentMonth(_lastCellSize, 7.0, animate: true);
  }

  @override
  void initState() {
    super.initState();
    _calculateDateRange();

    if (widget.scrollController != null) {
      _scrollController = widget.scrollController!;
    } else {
      double initialOffset = 0.0;
      try {
        final view = WidgetsBinding.instance.platformDispatcher.views.first;
        final physicalWidth = view.physicalSize.width;
        final dpr = view.devicePixelRatio;
        final screenWidth =
            (physicalWidth > 0 && dpr > 0) ? physicalWidth / dpr : 390.0;
        const horizontalPadding = 16.0;
        const spacing = 7.0;
        final contentWidth = screenWidth - (horizontalPadding * 2);
        final cellSize = (contentWidth - (spacing * 6)) / 7;
        initialOffset =
            _getOffsetForMonthIndex(_currentMonthIndex, cellSize, spacing);
      } catch (_) {}

      _scrollController = ScrollController(initialScrollOffset: initialOffset);
      _ownsController = true;
    }
  }

  @override
  void didUpdateWidget(covariant YearGridWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.entriesMap, oldWidget.entriesMap) ||
        widget.entriesMap.length != oldWidget.entriesMap.length) {
      final oldMin = _minYear;
      _calculateDateRange();
      if (_minYear != oldMin) {
        _hasScrolledToInitial = false;
      }
    }
  }

  void _calculateDateRange() {
    final now = DateTime.now();
    int minYear = now.year - 3;
    int maxYear = now.year + 2;

    for (final key in widget.entriesMap.keys) {
      final y = int.tryParse(key.split('-').first);
      if (y != null) {
        if (y < minYear) minYear = y;
        if (y > maxYear) maxYear = y;
      }
    }

    // Give 1 buffer year on each side for smooth infinite feel
    _minYear = minYear - 1;
    _maxYear = maxYear + 1;
    _totalMonths = (_maxYear - _minYear + 1) * 12;
    _currentMonthIndex = (now.year - _minYear) * 12 + (now.month - 1);
  }

  @override
  void dispose() {
    if (_ownsController) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  double _calculateMonthHeight(
      int year, int month, double cellSize, double spacing) {
    final startWeekday = DateTime(year, month, 1).weekday; // 1 = Mon .. 7 = Sun
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final totalSlots = (startWeekday - 1) + daysInMonth;
    final rowCount = (totalSlots / 7).ceil();

    // Exact component heights:
    // Header row: 52dp
    // Spacing: 12dp
    // Weekday labels: 20dp
    // Spacing: 8dp
    // Day rows: rowCount * cellSize + (rowCount - 1) * spacing
    // Bottom padding: 28dp
    const nonGridHeight = 52.0 + 12.0 + 20.0 + 8.0 + 28.0; // 120.0
    final gridHeight = rowCount * cellSize + (rowCount - 1) * spacing;

    return nonGridHeight + gridHeight;
  }

  double _getOffsetForMonthIndex(
      int targetIndex, double cellSize, double spacing) {
    double offset = 12.0; // ListView top padding
    for (int i = 0; i < targetIndex; i++) {
      final y = _minYear + (i ~/ 12);
      final m = (i % 12) + 1;
      offset += _calculateMonthHeight(y, m, cellSize, spacing);
    }
    return offset;
  }

  void _scrollToCurrentMonth(double cellSize, double spacing,
      {bool animate = false}) {
    if (!_scrollController.hasClients) return;
    final targetOffset =
        _getOffsetForMonthIndex(_currentMonthIndex, cellSize, spacing);
    final clampedOffset =
        targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent);

    if (animate) {
      _scrollController.animateTo(
        clampedOffset,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(clampedOffset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        const horizontalPadding = 16.0;
        const spacing = 7.0;
        final contentWidth = availableWidth - (horizontalPadding * 2);
        // 7 days per row
        final cellSize = (contentWidth - (spacing * 6)) / 7;
        _lastCellSize = cellSize;

        // Perform initial jump to current month once laid out
        if (!_hasScrolledToInitial) {
          _hasScrolledToInitial = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollToCurrentMonth(cellSize, spacing, animate: false);
          });
        }

        return ListView.builder(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(
            left: horizontalPadding,
            right: horizontalPadding,
            top: 12,
            bottom: 96,
          ),
          itemCount: _totalMonths,
          itemExtentBuilder: (int index, dimensions) {
            final year = _minYear + (index ~/ 12);
            final month = (index % 12) + 1;
            return _calculateMonthHeight(year, month, cellSize, spacing);
          },
          itemBuilder: (context, index) {
            final year = _minYear + (index ~/ 12);
            final month = (index % 12) + 1;
            return _buildMonthSection(
                context, year, month, cellSize, spacing, now);
          },
        );
      },
    );
  }

  Widget _buildMonthSection(
    BuildContext context,
    int year,
    int month,
    double cellSize,
    double spacing,
    DateTime now,
  ) {
    final theme = Theme.of(context);
    final startWeekday = DateTime(year, month, 1).weekday; // 1 = Mon .. 7 = Sun
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final totalSlots = (startWeekday - 1) + daysInMonth;
    final rowCount = (totalSlots / 7).ceil();

    // Count logged days in this month
    int loggedCount = 0;
    for (int day = 1; day <= daysInMonth; day++) {
      final key =
          '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
      if (widget.entriesMap.containsKey(key)) {
        loggedCount++;
      }
    }

    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final isCurrentMonth = now.year == year && now.month == month;
    final monthLabel =
        DateFormat.MMMM(localeTag).format(DateTime(year, month, 1));
    final weekdays = _localizedWeekdayInitials(localeTag);

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Month & Year Header
            SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        monthLabel,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: isCurrentMonth
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        '$year',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  // Monthly Logged Badge Pill
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isCurrentMonth
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          loggedCount == daysInMonth
                              ? Icons.check_circle_rounded
                              : Icons.insights_rounded,
                          size: 14,
                          color: isCurrentMonth
                              ? theme.colorScheme.onPrimaryContainer
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          l10n.entryMonthLoggedCount(loggedCount, daysInMonth),
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: isCurrentMonth
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Weekdays Row
            SizedBox(
              height: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: weekdays.map((w) {
                  return SizedBox(
                    width: cellSize,
                    child: Center(
                      child: Text(
                        w,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),

            // Day Grid Rows
            ...List.generate(rowCount, (rowIndex) {
              return Padding(
                padding: EdgeInsets.only(
                    bottom: rowIndex < rowCount - 1 ? spacing : 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(7, (colIndex) {
                    final slotIndex = rowIndex * 7 + colIndex;
                    final dayNumber = slotIndex - (startWeekday - 1) + 1;

                    if (dayNumber < 1 || dayNumber > daysInMonth) {
                      return SizedBox(width: cellSize, height: cellSize);
                    }

                    final date = DateTime(year, month, dayNumber);
                    final dateKey =
                        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                    final entry = widget.entriesMap[dateKey];
                    final isToday = now.year == year &&
                        now.month == month &&
                        now.day == dayNumber;

                    return SizedBox(
                      width: cellSize,
                      height: cellSize,
                      child: DayCellWidget(
                        date: date,
                        entry: entry,
                        palette: widget.palette,
                        isToday: isToday,
                        onDayTap: widget.onDayTap,
                        borderRadius: 10,
                        fontSize: 15,
                      ),
                    );
                  }),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
