import 'package:mybav/core/localization/app_language.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';

class MainBottomNavigation extends StatelessWidget {
  const MainBottomNavigation({
    super.key,
    required this.role,
    required this.onProfile,
    this.selectedIndex = 0,
    this.onHome,
    this.onSchedule,
    this.onAttendance,
    this.onNotifications,
    this.hasUnreadNotifications = false,
  });
  final String role;
  final VoidCallback onProfile;
  final int selectedIndex;
  final VoidCallback? onHome, onSchedule, onAttendance, onNotifications;
  final bool hasUnreadNotifications;
  bool get _admin => role == 'admin';
  bool get _student => role == 'student';

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 86,
    child: Stack(
      children: [
        const Positioned(
          top: 22,
          left: 0,
          right: 0,
          bottom: 0,
          child: ColoredBox(color: Colors.white),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _item(
                AppLanguage.tr('Trang chủ', 'Home'),
                selectedIndex == 0
                    ? (_admin
                          ? 'assets/home/admin_home.svg'
                          : 'assets/home/home.svg')
                    : 'assets/calendar/home_inactive.svg',
                _admin ? 22 : 24,
                selectedIndex == 0,
                onHome,
              ),
              _item(
                _admin
                    ? AppLanguage.tr('Lớp học', 'Classes')
                    : _student
                    ? AppLanguage.tr('Lịch học', 'Timetable')
                    : AppLanguage.tr('Lịch giảng\ndạy', 'Teaching\nschedule'),
                selectedIndex == 1
                    ? 'assets/calendar/calendar_active.svg'
                    : _admin
                    ? 'assets/home/admin_calendar.svg'
                    : 'assets/home/calendar.svg',
                _admin ? 22 : 24,
                selectedIndex == 1,
                onSchedule,
              ),
              Expanded(
                child: Column(
                  children: [
                    Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: onAttendance,
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 60,
                          height: 60,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selectedIndex == 2
                                ? AppTheme.yellow
                                : AppTheme.navy,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                          ),
                          child: SvgPicture.asset(
                            _admin
                                ? 'assets/home/clipboard.svg'
                                : selectedIndex == 2
                                ? 'assets/home/qr_student.svg'
                                : 'assets/home/qr_lecturer.svg',
                            colorFilter: _admin
                                ? ColorFilter.mode(
                                    selectedIndex == 2
                                        ? AppTheme.navy
                                        : AppTheme.yellow,
                                    BlendMode.srcIn,
                                  )
                                : null,
                            width: _admin ? 24 : 26,
                            height: _admin ? 24 : 26,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _admin
                          ? AppLanguage.tr('Yêu cầu', 'Requests')
                          : AppLanguage.tr('Điểm danh', 'Attendance'),
                      style: AppTheme.text(
                        10,
                        color: AppTheme.navy,
                        weight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              _item(
                AppLanguage.tr('Thông báo', 'Noti'),
                selectedIndex == 3
                    ? 'assets/icons/notifications/bell_active.svg'
                    : _admin
                    ? 'assets/home/admin_bell.svg'
                    : 'assets/home/bell.svg',
                24,
                selectedIndex == 3,
                onNotifications,
                badge: hasUnreadNotifications,
              ),
              _item(
                AppLanguage.tr('Tôi', 'Me'),
                selectedIndex == 4
                    ? 'assets/icons/profile/user_active.svg'
                    : _admin
                    ? 'assets/home/admin_user.svg'
                    : 'assets/home/user.svg',
                selectedIndex == 4 ? 24 : (_admin ? 22 : 24),
                selectedIndex == 4,
                onProfile,
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _item(
    String label,
    String asset,
    double size,
    bool selected,
    VoidCallback? onTap, {
    bool badge = false,
  }) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(top: 22),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Column(
            children: [
              const SizedBox(height: 10),
              SizedBox(
                width: 24,
                height: 24,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    SvgPicture.asset(asset, width: size, height: size),
                    if (badge)
                      Positioned(
                        top: -1,
                        right: -1,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppTheme.yellow,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTheme.text(
                  10,
                  color: selected ? AppTheme.yellow : AppTheme.navy,
                  weight: selected ? FontWeight.w700 : FontWeight.w500,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
