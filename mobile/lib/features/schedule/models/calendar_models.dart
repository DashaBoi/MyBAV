import 'package:mybav/core/localization/app_language.dart';

String get calendarErrorMessage => AppLanguage.tr(
  'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
  'Something went wrong. Please try again later.',
);

Map<String, dynamic> calendarObject(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('Invalid calendar object');
  }
  return value;
}

List<T> calendarList<T>(Object? value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) throw FormatException('Invalid calendar list');
  return value
      .map((item) => parse(calendarObject(item)))
      .toList(growable: false);
}

String calendarText(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing calendar text');
  }
  return value;
}

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime calendarDate(Object? value) {
  final text = calendarText(value);
  final date = DateTime.parse(text);
  if (dateKey(date) != text) throw FormatException('Invalid calendar date');
  return DateTime(date.year, date.month, date.day);
}

String shortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}';

DateTime vietnamToday() {
  final date = DateTime.now().toUtc().add(const Duration(hours: 7));
  return DateTime(date.year, date.month, date.day);
}

class CalendarShift {
  CalendarShift.fromJson(Map<String, dynamic> json)
    : number = json['number'] as int,
      startTime = calendarText(json['startTime']),
      endTime = calendarText(json['endTime']);
  final int number;
  final String startTime, endTime;
}

class CalendarWeekOption {
  CalendarWeekOption.fromJson(Map<String, dynamic> json)
    : number = json['number'] as int,
      start = calendarDate(json['startDate']),
      end = calendarDate(json['endDate']);
  final int number;
  final DateTime start, end;
  bool contains(DateTime date) => !date.isBefore(start) && !date.isAfter(end);
}

class CalendarRound {
  CalendarRound.fromJson(Map<String, dynamic> json)
    : number = json['number'] as int,
      start = calendarDate(json['startDate']),
      end = calendarDate(json['endDate']),
      weeks = calendarList(json['weeks'], CalendarWeekOption.fromJson);
  final int number;
  final DateTime start, end;
  final List<CalendarWeekOption> weeks;
}

class CalendarTerm {
  CalendarTerm.fromJson(Map<String, dynamic> json)
    : id = calendarText(json['id']),
      year = calendarText(json['academicYear']),
      semester = json['semester'] as int,
      name = calendarText(json['name']),
      rounds = calendarList(json['rounds'], CalendarRound.fromJson);
  final String id, year, name;
  final int semester;
  final List<CalendarRound> rounds;
  String get semesterLabel => semester == 3
      ? AppLanguage.tr('Hè', 'Summer')
      : AppLanguage.tr('HK$semester', 'S$semester');
}

class CalendarSelection {
  const CalendarSelection(this.termId, this.round, this.startDate)
    : emptyYear = null,
      emptySemester = null;
  // UI-only selection. Never sent to the week endpoint without actual data.
  const CalendarSelection.empty(String year, int semester)
    : termId = '',
      round = 0,
      startDate = '',
      emptyYear = year,
      emptySemester = semester;
  final String termId, startDate;
  final int round;
  final String? emptyYear;
  final int? emptySemester;
  bool get isEmptyTerm => emptyYear != null;
}

class CalendarOptions {
  CalendarOptions.fromJson(Map<String, dynamic> json)
    : today = calendarDate(json['today']),
      shifts = calendarList(json['shifts'], CalendarShift.fromJson),
      terms = calendarList(json['terms'], CalendarTerm.fromJson) {
    if (shifts.length != 4 ||
        shifts.asMap().entries.any((e) => e.value.number != e.key + 1) ||
        terms.any(
          (t) => t.rounds.isEmpty || t.rounds.any((r) => r.weeks.isEmpty),
        )) {
      throw FormatException('Invalid calendar options');
    }
  }
  final DateTime today;
  final List<CalendarShift> shifts;
  final List<CalendarTerm> terms;
  CalendarTerm term(CalendarSelection selection) =>
      terms.firstWhere((t) => t.id == selection.termId);
  CalendarRound round(CalendarSelection selection) =>
      term(selection).rounds.firstWhere((r) => r.number == selection.round);
  bool supports(CalendarSelection selection) {
    if (selection.isEmptyTerm) {
      return terms.any((t) => t.year == selection.emptyYear);
    }
    for (final t in terms) {
      if (t.id != selection.termId) continue;
      for (final r in t.rounds) {
        if (r.number == selection.round &&
            r.weeks.any((w) => dateKey(w.start) == selection.startDate)) {
          return true;
        }
      }
    }
    return false;
  }

  CalendarSelection selectionForSemester(String year, int semester) {
    for (final term in terms) {
      if (term.year == year && term.semester == semester) {
        final round = term.rounds.first;
        return CalendarSelection(
          term.id,
          round.number,
          dateKey(round.weeks.first.start),
        );
      }
    }
    return CalendarSelection.empty(year, semester);
  }

  CalendarSelection restoreSelection(CalendarSelection previous) {
    if (previous.isEmptyTerm &&
        terms.any((t) => t.year == previous.emptyYear)) {
      return selectionForSemester(previous.emptyYear!, previous.emptySemester!);
    }
    return supports(previous) ? previous : initialSelection();
  }

  CalendarSelection initialSelection() {
    final regularTerms = terms.where((t) => !t.year.startsWith('D')).toList();
    final pool = regularTerms.isNotEmpty ? regularTerms : terms;

    final candidates = <({CalendarTerm term, CalendarRound round})>[
      for (final t in pool)
        for (final r in t.rounds) (term: t, round: r),
    ];
    if (candidates.isEmpty) throw FormatException('No available term');
    int distance(CalendarRound r) {
      if (today.isBefore(r.start)) return r.start.difference(today).inDays;
      if (today.isAfter(r.end)) return today.difference(r.end).inDays;
      return 0;
    }

    candidates.sort((a, b) => distance(a.round).compareTo(distance(b.round)));
    final selected = candidates.first;
    final week = selected.round.weeks.firstWhere(
          (w) => w.contains(today),
      orElse: () => today.isBefore(selected.round.start)
          ? selected.round.weeks.first
          : selected.round.weeks.last,
    );
    return CalendarSelection(
      selected.term.id,
      selected.round.number,
      dateKey(week.start),
    );
  }
}

class CalendarLesson {
  CalendarLesson.fromJson(Map<String, dynamic> json)
    : id = calendarText(json['lessonId']),
      sectionId = calendarText(json['sectionId']),
      sectionCode = calendarText(json['sectionCode']),
      courseCode = calendarText(json['courseCode']),
      courseName = calendarText(json['courseName']),
      lecturerName = calendarText(json['lecturerName']),
      shift = json['shift'] as int,
      room = calendarText(json['room']),
      mode = calendarText(json['deliveryMode']),
      status = calendarText(json['status']),
      replacesLessonId = json['replacesLessonId'] as String?,
      changeReason = json['changeReason'] as String?,
      note = json['note'] as String?;
  final String id, sectionId, sectionCode, courseCode, courseName, lecturerName;
  final int shift;
  final String room, mode, status;
  final String? replacesLessonId, changeReason, note;
  bool get cancelled => status == 'cancelled';
  bool get replacement => replacesLessonId?.trim().isNotEmpty == true;
  String get roomLabel => mode == 'online' ? 'Online' : room;
}

class CalendarDay {
  CalendarDay.fromJson(Map<String, dynamic> json)
    : date = calendarDate(json['date']),
      lessons = calendarList(json['lessons'], CalendarLesson.fromJson);
  final DateTime date;
  final List<CalendarLesson> lessons;
}

class CalendarWeek {
  CalendarWeek.fromJson(Map<String, dynamic> json)
    : start = calendarDate(json['startDate']),
      end = calendarDate(json['endDate']),
      termId = calendarText(json['termId']),
      round = json['round'] as int,
      days = calendarList(json['days'], CalendarDay.fromJson) {
    if (days.length != 7 ||
        start.weekday != DateTime.monday ||
        days.asMap().entries.any(
          (e) =>
              dateKey(e.value.date) !=
              dateKey(start.add(Duration(days: e.key))),
        )) {
      throw FormatException('Invalid calendar week');
    }
  }
  final DateTime start, end;
  final String termId;
  final int round;
  final List<CalendarDay> days;
  // Match the six-column Figma layout; include Sunday if it has a lesson.
  List<CalendarDay> get visibleDays =>
      days.last.lessons.isEmpty ? days.take(6).toList() : days;
}
