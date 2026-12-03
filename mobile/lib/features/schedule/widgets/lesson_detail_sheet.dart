import 'package:mybav/core/localization/app_language.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';

import '../models/calendar_models.dart';
import '../../attendance/screens/attendance_link_sheet.dart';
import '../../profile/profile_ui.dart';
import '../../leave/models/teaching_leave_models.dart';
import '../../leave/services/teaching_leave_api.dart';
import '../../leave/screens/teaching_leave_form.dart';

Future<void> showLessonDetail(
  BuildContext context,
  CalendarDay day,
  CalendarLesson lesson, {
  required bool isLecturer,
}) async {
  final openAttendance = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: AppTheme.navy.withValues(alpha: .6),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(ctx).height * .9,
      ),
      child: _LessonDetail(day: day, lesson: lesson, isLecturer: isLecturer),
    ),
  );
  if (openAttendance == true && context.mounted) {
    await showAttendanceLinkSheet(
      context,
      lessonId: lesson.id,
      title: lesson.courseName,
      subtitle:
          '${lesson.sectionCode} · ${shortDate(day.date)}/${day.date.year} · ${AppLanguage.tr('Ca', 'Period')} ${lesson.shift}',
    );
  }
}

class _LessonDetail extends StatefulWidget {
  final CalendarDay day;
  final CalendarLesson lesson;
  final bool isLecturer;
  const _LessonDetail({
    required this.day,
    required this.lesson,
    required this.isLecturer,
  });
  @override
  State<_LessonDetail> createState() => _LessonDetailState();
}

class _LessonDetailState extends State<_LessonDetail> {
  final _api = TeachingLeaveApi();
  TeachingLeaveDetail? _detail;
  bool _loading = true;
  Object? _error;
  String get language => _detail?.language ?? 'vi';
  String tr(String vi, String en) => profileText(language, vi, en);
  bool get cancelled =>
      _detail?.original.status == 'cancelled' || widget.lesson.cancelled;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await _api.get(widget.lesson.id);
      if (mounted) setState(() => _detail = detail);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _options() async {
    final d = _detail;
    if (d == null) return;
    final chosen = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('Tùy chọn', 'Options'),
                style: AppTheme.text(
                  18,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              profileAction(
                d.request == null
                    ? tr('Xin nghỉ', 'Report absence')
                    : tr('Xem báo nghỉ', 'View absence report'),
                () => Navigator.pop(ctx, true),
                outlined: true,
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen != true || !mounted) return;
    await showTeachingLeaveForm(context, d);
    if (mounted) await _load();
  }

  Widget _row(String label, String value, {bool last = false}) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: AppTheme.pale)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: AppTheme.text(
              12,
              color: AppTheme.muted,
              weight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.text(
              14,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _lessonCard(
    String title, {
    LeaveSlot? slot,
    bool pending = false,
  }) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
    decoration: BoxDecoration(
      color: pending ? Colors.white : const Color(0xFFF1F2FA),
      borderRadius: BorderRadius.circular(14),
      border: pending ? Border.all(color: AppTheme.muted) : null,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: AppTheme.text(
                  14,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
            ),
            if (slot?.status == 'cancelled' ||
                (!pending && cancelled && slot == null))
              Text(
                tr('Bị hủy', 'Cancelled'),
                style: AppTheme.text(
                  10,
                  color: AppTheme.muted,
                  weight: FontWeight.w700,
                ),
              ),
            if (slot != null && slot.status != 'cancelled')
              Text(
                tr('Lịch mới', 'New schedule'),
                style: AppTheme.text(
                  10,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
          ],
        ),
        if (slot != null)
          Text(
            '${shortDate(DateTime.parse(slot.date))}/${DateTime.parse(slot.date).year} · ${tr('Ca', 'Period')} ${slot.shift}',
            style: AppTheme.text(12, color: AppTheme.muted),
          ),
        _row(
          tr('Lớp', 'Class'),
          pending
              ? tr('Chưa cập nhật', 'Not scheduled')
              : widget.lesson.sectionCode,
        ),
        _row(
          tr('Môn', 'Course'),
          pending
              ? tr('Chưa cập nhật', 'Not scheduled')
              : widget.lesson.courseName,
        ),
        _row(
          tr('Phòng', 'Room'),
          pending
              ? tr('Chưa cập nhật', 'Not scheduled')
              : (slot?.deliveryMode ?? widget.lesson.mode) == 'online'
              ? tr('Học online', 'Online')
              : slot?.room ?? widget.lesson.room,
        ),
        if (!cancelled)
          _row(
            tr('Giảng viên', 'Lecturer'),
            widget.lesson.lecturerName,
            last: true,
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final d = _detail;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCDCE2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              cancelled
                  ? tr('Buổi học bị hủy', 'Cancelled lesson')
                  : widget.isLecturer
                  ? tr('Chi tiết buổi dạy', 'Teaching session details')
                  : tr('Chi tiết buổi học', 'Lesson details'),
              style: AppTheme.text(
                18,
                color: AppTheme.navy,
                weight: FontWeight.w700,
              ),
            ),
            Text(
              '${_weekday(widget.day.date)} · ${shortDate(widget.day.date)}/${widget.day.date.year} · ${tr('Ca', 'Period')} ${widget.lesson.shift}',
              style: AppTheme.text(
                12,
                color: AppTheme.muted,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            _lessonCard(
              cancelled
                  ? tr('Buổi bị hủy', 'Cancelled lesson')
                  : tr('Buổi học', 'Lesson'),
              slot: cancelled ? d?.original : null,
            ),
            if (cancelled) ...[
              const SizedBox(height: 12),
              if (_loading)
                Center(child: CircularProgressIndicator())
              else if (_error == null)
                _lessonCard(
                  tr('Đã cập nhật', 'Updated schedule'),
                  slot: d?.request?.makeup,
                  pending: d?.request?.makeup == null,
                ),
            ] else if (widget.lesson.replacement) ...[
              const SizedBox(height: 12),
              Text(
                tr('Buổi học thay thế', 'Makeup lesson'),
                style: AppTheme.text(
                  13,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
            ],
            if (!cancelled &&
                widget.lesson.note?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Text(
                widget.lesson.note!,
                style: AppTheme.text(12, color: AppTheme.muted),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                teachingLeaveError(_error!, language),
                style: AppTheme.text(12, color: const Color(0xFFB3261E)),
              ),
              TextButton(onPressed: _load, child: Text(tr('Thử lại', 'Retry'))),
            ],
            if (widget.isLecturer && !cancelled) ...[
              const SizedBox(height: 12),
              profileAction(
                tr('Tạo link điểm danh', 'Create attendance link'),
                () => Navigator.pop(context, true),
              ),
            ],
            if (widget.isLecturer &&
                d != null &&
                (d.canReport || d.request != null)) ...[
              const SizedBox(height: 8),
              profileAction(
                tr('Tùy chọn', 'Options'),
                _options,
                outlined: true,
              ),
            ],
            if (d?.canSchedule == true) ...[
              const SizedBox(height: 12),
              profileAction(
                tr('Cập nhật lịch bù', 'Schedule makeup lesson'),
                () async {
                  await showTeachingLeaveForm(context, d!, schedule: true);
                  if (mounted) await _load();
                },
              ),
            ],
            if (_loading && !cancelled)
              Padding(
                padding: EdgeInsets.all(8),
                child: LinearProgressIndicator(),
              ),
            const SizedBox(height: 12),
            profileAction(
              tr('Đóng', 'Close'),
              () => Navigator.pop(context),
              outlined: true,
            ),
          ],
        ),
      ),
    );
  }

  String _weekday(DateTime date) => language == 'en'
      ? const [
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
          'Sunday',
        ][date.weekday - 1]
      : date.weekday == 7
      ? 'Chủ nhật'
      : 'Thứ ${date.weekday + 1}';
}
