import 'package:mybav/core/localization/app_language.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../models/calendar_models.dart';
import 'lesson_detail_sheet.dart';

class WeeklyCalendarGrid extends StatelessWidget {
  const WeeklyCalendarGrid({
    super.key,
    required this.week,
    required this.shifts,
    required this.isLecturer,
    required this.onRefresh,
  });
  final CalendarWeek week;
  final List<CalendarShift> shifts;
  final bool isLecturer;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final days = week.visibleDays;
    final today = dateKey(vietnamToday());
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellWidth = math
            .max(44.0, (constraints.maxWidth - 74) / 6)
            .toDouble();
        final gridWidth =
            16 + 40 + 3 + days.length * cellWidth + (days.length - 1) * 3;
        final baseHeight = ((constraints.maxHeight - 48 - 25) / 4)
            .clamp(104.0, 160.0)
            .toDouble();
        // One horizontal scroll keeps the header aligned with the cells.
        // Only the body scrolls vertically, so the weekday header stays pinned.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: gridWidth,
            height: constraints.maxHeight,
            child: Column(
              children: [
                Container(
                  color: AppTheme.navy,
                  padding: EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text(
                          '${shortDate(days.first.date)}\n${shortDate(days.last.date)}',
                          textAlign: TextAlign.center,
                          style: AppTheme.text(
                            9,
                            color: Color(0xFFCCCCEA),
                            height: 1.25,
                          ),
                        ),
                      ),
                      SizedBox(width: 3),
                      for (var i = 0; i < days.length; i++) ...[
                        if (i > 0) SizedBox(width: 3),
                        SizedBox(
                          width: cellWidth,
                          height: 40,
                          child: Column(
                            children: [
                              Text(
                                AppLanguage.weekday(
                                  days[i].date.weekday,
                                  short: true,
                                ),
                                style: AppTheme.text(
                                  13,
                                  weight: FontWeight.w700,
                                  color: dateKey(days[i].date) == today
                                      ? AppTheme.yellow
                                      : Colors.white,
                                  height: 1.2,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                '${days[i].date.day}',
                                style: AppTheme.text(
                                  10,
                                  color: dateKey(days[i].date) == today
                                      ? AppTheme.yellow
                                      : Color(0xFFCCCCEA),
                                  height: 1.2,
                                ),
                              ),
                              SizedBox(height: 2),
                              if (dateKey(days[i].date) == today)
                                Container(
                                  width: 5,
                                  height: 5,
                                  color: AppTheme.yellow,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppTheme.navy,
                    onRefresh: onRefresh,
                    child: SingleChildScrollView(
                      physics: AlwaysScrollableScrollPhysics(),
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Column(
                          children: [
                            for (
                              var index = 0;
                              index < shifts.length;
                              index++
                            ) ...[
                              if (index > 0) const SizedBox(height: 3),
                              _shiftRow(
                                context,
                                days,
                                shifts[index],
                                cellWidth,
                                baseHeight,
                                today,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _shiftRow(
    BuildContext context,
    List<CalendarDay> days,
    CalendarShift shift,
    double width,
    double baseHeight,
    String today,
  ) {
    final byDay = [
      for (final day in days)
        day.lessons.where((l) => l.shift == shift.number).toList(),
    ];
    final count = byDay.fold<int>(
      1,
      (maximum, values) => math.max(maximum, values.length).toInt(),
    );
    final height = count * baseHeight + (count - 1) * 3;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 40,
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                AppLanguage.tr('Ca ${shift.number}', 'Period ${shift.number}'),
                style: AppTheme.text(
                  12,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              SizedBox(height: 2),
              Text(
                shift.startTime,
                style: AppTheme.text(9, color: AppTheme.muted, height: 1.2),
              ),
              Text(
                shift.endTime,
                style: AppTheme.text(9, color: AppTheme.muted, height: 1.2),
              ),
            ],
          ),
        ),
        SizedBox(width: 3),
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          SizedBox(
            width: width,
            child: byDay[i].isEmpty
                ? Semantics(
                    label: AppLanguage.tr(
                      '${shortDate(days[i].date)}, ca ${shift.number}: Trống',
                      '${shortDate(days[i].date)}, period ${shift.number}: Free',
                    ),
                    child: CustomPaint(
                      painter: const _DashedBorder(),
                      child: SizedBox(height: height),
                    ),
                  )
                : Column(
                    children: [
                      for (var n = 0; n < byDay[i].length; n++) ...[
                        if (n > 0) const SizedBox(height: 3),
                        _lessonCard(
                          context,
                          days[i],
                          byDay[i][n],
                          baseHeight,
                          dateKey(days[i].date) == today,
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  Widget _lessonCard(
    BuildContext context,
    CalendarDay day,
    CalendarLesson lesson,
    double height,
    bool today,
  ) {
    final dark = today && !lesson.cancelled && !lesson.replacement;
    final background = lesson.cancelled
        ? const Color(0xFFDCDCE2)
        : lesson.replacement
        ? const Color(0xFFFFF1D6)
        : dark
        ? AppTheme.navy
        : AppTheme.pale;
    final foreground = lesson.cancelled
        ? const Color(0xFF80818F)
        : dark
        ? Colors.white
        : AppTheme.navy;
    final decoration = lesson.cancelled
        ? TextDecoration.lineThrough
        : TextDecoration.none;
    final code = isLecturer ? lesson.sectionCode : lesson.courseCode;
    return Tooltip(
      message:
          '${lesson.sectionCode}\n${lesson.courseName}\n${lesson.roomLabel}',
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: lesson.replacement
              ? const BorderSide(color: AppTheme.yellow)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            await showLessonDetail(
              context,
              day,
              lesson,
              isLecturer: isLecturer,
            );
            if (context.mounted) await onRefresh();
          },
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isLecturer)
                    Text(
                      code,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.text(
                        10,
                        color: foreground,
                        weight: FontWeight.w700,
                        height: 1.1,
                      ).copyWith(decoration: decoration),
                    )
                  else
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        code,
                        maxLines: 1,
                        style: AppTheme.text(
                          11,
                          color: foreground,
                          weight: FontWeight.w700,
                          height: 1.1,
                        ).copyWith(decoration: decoration),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        lesson.courseName,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.text(
                          9,
                          color: foreground,
                          weight: FontWeight.w600,
                          height: 1.15,
                        ).copyWith(decoration: decoration),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      lesson.roomLabel,
                      maxLines: 1,
                      style: AppTheme.text(
                        10,
                        color: dark ? AppTheme.yellow : foreground,
                        weight: FontWeight.w600,
                        height: 1.1,
                      ).copyWith(decoration: decoration),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(.5, .5, size.width - 1, size.height - 1),
          const Radius.circular(10),
        ),
      );
    final paint = Paint()
      ..color = Color(0xFFD5D7EA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (double distance = 0; distance < metric.length; distance += 6) {
        canvas.drawPath(
          metric.extractPath(
            distance,
            math.min(distance + 3, metric.length).toDouble(),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder oldDelegate) => false;
}

class CalendarLegend extends StatelessWidget {
  const CalendarLegend({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        _item(AppLanguage.tr('Hôm nay', 'Today'), AppTheme.navy),
        _item(AppLanguage.tr('Bình thường', 'Normal'), AppTheme.pale),
        _item(AppLanguage.tr('Bị hủy', 'Cancelled'), const Color(0xFFDCDCE2)),
        _item(
          AppLanguage.tr('Lịch mới', 'New schedule'),
          const Color(0xFFFFF1D6),
          border: AppTheme.yellow,
        ),
      ],
    ),
  );
  Widget _item(String label, Color color, {Color? border}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
          border: border == null ? null : Border.all(color: border),
        ),
      ),
      const SizedBox(width: 4),
      Text(
        label,
        style: AppTheme.text(9, color: AppTheme.muted, weight: FontWeight.w400),
      ),
    ],
  );
}
