import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../models/calendar_models.dart';

Future<void> showLessonDetail(BuildContext context, CalendarDay day,
    CalendarLesson lesson, {required bool isLecturer}) async {
  await showModalBottomSheet<void>(
    context: context, isScrollControlled: true, backgroundColor: Colors.white,
    barrierColor: AppTheme.navy.withValues(alpha: .6),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .9),
      child: SafeArea(top: false, child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4,
            decoration: BoxDecoration(color: const Color(0xFFDCDCE2),
              borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 12),
          Text(isLecturer ? 'Chi tiết buổi dạy' : 'Chi tiết buổi học',
            style: AppTheme.text(18, color: AppTheme.navy, weight: FontWeight.w700)),
          Text('${_weekday(day.date)} ${shortDate(day.date)}/${day.date.year} · Ca ${lesson.shift}',
            style: AppTheme.text(12, color: AppTheme.muted, weight: FontWeight.w600)),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            decoration: BoxDecoration(color: const Color(0xFFF1F2FA), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Buổi học', style: AppTheme.text(14, color: AppTheme.navy, weight: FontWeight.w700)),
              const SizedBox(height: 6),
              _row('Lớp', lesson.sectionCode),
              _row('Môn', lesson.courseName),
              _row('Phòng', lesson.mode == 'online' ? 'Học online' : lesson.room),
              _row('Giảng viên', lesson.lecturerName, last: true),
            ])),
          if (lesson.cancelled || lesson.replacement ||
              lesson.changeReason?.trim().isNotEmpty == true || lesson.note?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF1D6), borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (lesson.cancelled) Text('Buổi học đã bị hủy',
                  style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w700)),
                if (lesson.replacement) Text('Buổi học thay thế',
                  style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w700)),
                if (lesson.changeReason?.trim().isNotEmpty == true)
                  Text(lesson.changeReason!, style: AppTheme.text(12, color: AppTheme.navy)),
                if (lesson.note?.trim().isNotEmpty == true)
                  Text(lesson.note!, style: AppTheme.text(12, color: AppTheme.navy)),
              ])),
          ],
          const SizedBox(height: 12),
          SizedBox(height: 44, child: OutlinedButton(
            style: OutlinedButton.styleFrom(side: const BorderSide(color: AppTheme.navy, width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Đóng', style: AppTheme.text(14, color: AppTheme.navy, weight: FontWeight.w700)),
          )),
        ]),
      )),
    ),
  );
}

String _weekday(DateTime date) => const [
  'Thứ Hai,', 'Thứ Ba,', 'Thứ Tư,', 'Thứ Năm,', 'Thứ Sáu,', 'Thứ Bảy,', 'Chủ Nhật,',
][date.weekday - 1];

Widget _row(String label, String value, {bool last = false}) => Container(
  padding: const EdgeInsets.symmetric(vertical: 9),
  decoration: BoxDecoration(border: last ? null :
    const Border(bottom: BorderSide(color: AppTheme.pale))),
  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    SizedBox(width: 78, child: Text(label,
      style: AppTheme.text(12, color: AppTheme.muted, weight: FontWeight.w600))),
    const SizedBox(width: 12),
    Expanded(child: Text(value, textAlign: TextAlign.right,
      style: AppTheme.text(14, color: AppTheme.navy, weight: FontWeight.w700))),
  ]),
);
