import 'package:mybav/core/localization/app_language.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mybav/app/app_theme.dart';
import 'attendance_link_sheet.dart';

// Compatibility for any older navigation still referencing AttendanceSessionPage.
// The app displays link/code only; the QR image is rendered by the browser page.
class AttendanceSessionPage extends StatelessWidget {
  final String lessonId, title, subtitle;
  const AttendanceSessionPage({
    super.key,
    required this.lessonId,
    required this.title,
    required this.subtitle,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: AppTheme.navy,
      foregroundColor: Colors.white,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      title: Text(
        AppLanguage.tr('Link điểm danh', 'Attendance link'),
        style: AppTheme.text(18, weight: FontWeight.w700),
      ),
    ),
    body: AttendanceLinkPanel(
      lessonId: lessonId,
      title: title,
      subtitle: subtitle,
      onDismiss: () => Navigator.pop(context),
    ),
  );
}
