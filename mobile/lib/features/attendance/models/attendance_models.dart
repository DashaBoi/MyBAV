import 'package:mybav/core/localization/app_language.dart';

String get attendanceErrorMessage => AppLanguage.tr(
  'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
  'Something went wrong. Please try again later.',
);

class AttendanceLesson {
  final String id, sectionCode, courseName, lecturerName, date, room;
  final int shift;
  final bool online, cancelled, withinWindow;
  AttendanceLesson.fromJson(Map<String, dynamic> j)
    : id = j['lessonId'] as String,
      sectionCode = j['sectionCode'] as String,
      courseName = j['courseName'] as String,
      lecturerName = j['lecturerName'] as String,
      date = j['date'] as String,
      room = j['room'] as String,
      shift = (j['shift'] as num).toInt(),
      online = j['online'] == true,
      cancelled = j['cancelled'] == true,
      withinWindow = j['withinWindow'] == true;
  String get title => '$courseName · $sectionCode';
  String get subtitle =>
      '$date · ${AppLanguage.tr('Ca', 'Period')} $shift · ${online ? AppLanguage.tr('Học online', 'Online') : room}';
}

class AttendanceSession {
  final String id, status;
  final String? code, qrPayload;
  final DateTime? openedAt, closedAt;
  final int checkedIn, total;
  AttendanceSession.fromJson(Map<String, dynamic> j)
    : id = j['sessionId'] as String,
      status = j['status'] as String,
      code = j['code'] as String?,
      qrPayload = j['qrPayload'] as String?,
      openedAt = DateTime.tryParse(j['openedAt'] as String? ?? ''),
      closedAt = DateTime.tryParse(j['closedAt'] as String? ?? ''),
      checkedIn = (j['checkedIn'] as num).toInt(),
      total = (j['total'] as num).toInt();
  bool get isOpen => status == 'open';
  String get formattedCode =>
      code == null ? '' : '${code!.substring(0, 3)} ${code!.substring(3)}';
}

class AttendanceResult {
  final String lessonId, status;
  final DateTime? checkedInAt;
  AttendanceResult.fromJson(Map<String, dynamic> j)
    : lessonId = j['lessonId'] as String,
      status = j['status'] as String,
      checkedInAt = DateTime.tryParse(j['checkedInAt'] as String? ?? '');
  String get label => switch (status) {
    'present' => AppLanguage.tr('Có mặt', 'Present'),
    'late' => AppLanguage.tr('Đi muộn', 'Late'),
    'absent' => AppLanguage.tr('Vắng', 'Absent'),
    'excused' => AppLanguage.tr('Nghỉ phép', 'Excused'),
    _ => AppLanguage.tr('Đã ghi nhận', 'Recorded'),
  };
}

String attendanceTime(DateTime? value) {
  if (value == null) return '—';
  final t = value.toUtc().add(const Duration(hours: 7));
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
