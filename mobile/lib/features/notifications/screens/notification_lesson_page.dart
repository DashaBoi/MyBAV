import 'package:mybav/core/localization/app_language.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mybav/app/app_theme.dart';
import 'package:mybav/features/auth/models/app_user.dart';
import 'package:mybav/features/schedule/models/calendar_models.dart';
import 'package:mybav/features/schedule/services/calendar_api.dart';
import 'package:mybav/features/schedule/widgets/weekly_calendar_grid.dart';
import '../models/notification_models.dart';
import '../services/notification_api.dart';

class NotificationLessonPage extends StatefulWidget {
  final AppUser profile;
  final NoticeLesson lesson;
  const NotificationLessonPage({
    super.key,
    required this.profile,
    required this.lesson,
  });
  @override
  State<NotificationLessonPage> createState() => _NotificationLessonPageState();
}

class _NotificationLessonPageState extends State<NotificationLessonPage> {
  CalendarOptions? _options;
  CalendarWeek? _week;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final api = CalendarApi(), target = widget.lesson;
      final options = await api.getOptions();
      CalendarSelection? selection;
      final date = calendarDate(target.date);
      for (final term in options.terms) {
        if (term.id != target.termId) continue;
        for (final round in term.rounds) {
          if (target.rounds.isNotEmpty && !target.rounds.contains(round.number))
            continue;
          for (final week in round.weeks) {
            if (week.contains(date)) {
              selection = CalendarSelection(
                term.id,
                round.number,
                dateKey(week.start),
              );
              break;
            }
          }
          if (selection != null) break;
        }
        if (selection != null) break;
      }
      if (selection == null)
        throw NotificationException(
          AppLanguage.tr(
            'Không tìm thấy tuần học tương ứng trong lịch của bạn.',
            'No matching week was found in your timetable.',
          ),
        );
      final week = await api.getWeek(selection);
      if (mounted)
        setState(() {
          _options = options;
          _week = week;
        });
    } catch (e) {
      if (mounted)
        setState(
          () => _error = e is NotificationException
              ? e.message
              : notificationError,
        );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F5FB),
    appBar: AppBar(
      backgroundColor: AppTheme.navy,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      title: Text(
        AppLanguage.tr(
          'Lịch học · ${widget.lesson.date}',
          'Timetable · ${widget.lesson.date}',
        ),
        style: AppTheme.text(16, weight: FontWeight.w700),
      ),
    ),
    body: _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: AppTheme.text(14, color: AppTheme.navy),
                  ),
                  TextButton(
                    onPressed: _load,
                    child: Text(AppLanguage.tr('Thử lại', 'Retry')),
                  ),
                ],
              ),
            ),
          )
        : _week == null
        ? Center(child: CircularProgressIndicator())
        : WeeklyCalendarGrid(
            week: _week!,
            shifts: _options!.shifts,
            isLecturer: widget.profile.role == 'lecturer',
            onRefresh: _load,
          ),
  );
}
