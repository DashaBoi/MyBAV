import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../models/lecturer_models.dart';

String lecturerText(String language, String vi, String en) =>
    profileText(language, vi, en);
String lecturerTranslated(String language, String vi, String en) =>
    language == 'en' && en.isNotEmpty ? en : vi;
String lecturerPosition(String language, LecturerCard p) =>
    p.positionEn.isNotEmpty && language == 'en'
    ? p.positionEn
    : language == 'en' && p.position == 'Giảng viên'
    ? 'Lecturer'
    : p.position;
String lecturerDepartment(String language, LecturerCard p) =>
    p.departmentEn.isNotEmpty && language == 'en'
    ? p.departmentEn
    : language == 'en' && p.department == 'Viện Đào tạo quốc tế'
    ? 'Institute of International Education'
    : p.department;
Widget lecturerIcon(String name, {double size = 20}) {
  final (width, height) = switch (name) {
    'search' => (22.0, 22.0),
    'information' => (20.0, 20.0),
    'phone' => (16.1667, 16.1667),
    'qualification' => (18.6667, 14.5),
    'external' => (13.9915, 13.9915),
    _ => (size, size),
  };
  return SizedBox(
    width: size,
    height: size,
    child: Center(
      child: SvgPicture.asset(
        'assets/icons/lecturers/$name.svg',
        width: width,
        height: height,
      ),
    ),
  );
}

class LecturerPortrait extends StatelessWidget {
  final LecturerCard lecturer;
  final double width, height, radius;
  const LecturerPortrait({
    super.key,
    required this.lecturer,
    required this.width,
    required this.height,
    this.radius = 16,
  });
  String get initials {
    final parts = lecturer.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((v) => v.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts
        .skip(parts.length > 1 ? parts.length - 2 : 0)
        .map((p) => String.fromCharCode(p.runes.first))
        .join()
        .toUpperCase();
  }

  Widget fallback() => ColoredBox(
    color: profileBackground,
    child: Center(
      child: Text(
        initials,
        style: AppTheme.text(28, color: AppTheme.navy, weight: FontWeight.w700),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: SizedBox(
      width: width,
      height: height,
      child: lecturer.avatarUrl.isEmpty
          ? fallback()
          : Image.network(
              lecturer.avatarUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, error, stack) => fallback(),
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : fallback(),
            ),
    ),
  );
}

Widget lecturerFailure(String language, VoidCallback retry) => Center(
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          lecturerText(
            language,
            'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
            'Something went wrong. Please try again later.',
          ),
          textAlign: TextAlign.center,
          style: AppTheme.text(14, color: AppTheme.navy),
        ),
        TextButton(
          onPressed: retry,
          child: Text(lecturerText(language, 'Thử lại', 'Retry')),
        ),
      ],
    ),
  ),
);
