import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'dart:async';

import 'package:mybav/app/app_theme.dart';
import 'package:mybav/features/admin/screens/admin_shell.dart';
import 'package:mybav/shared/widgets/main_bottom_navigation.dart';
import 'package:mybav/features/auth/models/app_user.dart';
import 'package:mybav/features/home/widgets/home_header.dart';
import 'package:mybav/features/home/widgets/today_schedule_card.dart';
import 'package:mybav/features/home/services/schedule_api.dart';
import 'package:mybav/features/schedule/screens/calendar_page.dart';
import 'package:mybav/features/attendance/screens/attendance_page.dart';
import 'package:mybav/features/profile/screens/profile_page.dart';
import 'package:mybav/features/notifications/screens/notifications_page.dart';
import 'package:mybav/features/notifications/services/notification_store.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.profile,
    required this.onLogout,
    this.useDemoData = true,
  });

  final AppUser profile;
  final Future<void> Function() onLogout;

  // Tắt khi nối dữ liệu thật từ backend.
  final bool useDemoData;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  bool _loggingOut = false;
  int _selectedIndex = 0;
  bool get _isAdmin => widget.profile.role == 'admin';
  bool get _isLecturer => widget.profile.role == 'lecturer';
  late final NotificationStore _notifications;

  void _onNotificationsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  String get _notice {
    if (_isAdmin) return '2 yêu cầu đang chờ xử lý';

    if (_isLecturer) {
      return 'Đổi phòng 261IS26A01 · Ca 3';
    }

    return '[Khẩn] Hủy buổi học · Thứ Sáu, Ca 3';
  }

  String get _roleLabel {
    switch (widget.profile.role) {
      case 'admin':
        return 'Quản trị viên';
      case 'lecturer':
        return 'Giảng viên';
      default:
        return 'Sinh viên';
    }
  }

  Future<void> _showProfile() async {
    final shouldLogout = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.profile.fullName,
                  style: AppTheme.text(
                    20,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.profile.email,
                  style: AppTheme.text(14, color: AppTheme.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  _roleLabel,
                  style: AppTheme.text(14, color: AppTheme.muted),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.yellow,
                      foregroundColor: AppTheme.navy,
                    ),
                    onPressed: () {
                      Navigator.of(sheetContext).pop(true);
                    },
                    child: const Text('Đăng xuất'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (shouldLogout != true || !mounted || _loggingOut) {
      return;
    }

    setState(() => _loggingOut = true);

    try {
      await widget.onLogout();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa thể đăng xuất. Vui lòng thử lại.')),
      );
    } finally {
      if (mounted) {
        setState(() => _loggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isAdmin) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: AdminShell(
          key: ValueKey('admin-${widget.profile.uid}'),
          profile: widget.profile,
          onLogout: widget.onLogout,
        ),
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F5FB),
        body: _selectedIndex == 1
            ? CalendarPage(profile: widget.profile)
            : _selectedIndex == 2
            ? AttendancePage(
                role: widget.profile.role,
                onDone: () {
                  setState(() => _selectedIndex = 0);
                  _loadSchedule();
                },
              )
            : _selectedIndex == 3
            ? NotificationsPage(profile: widget.profile, store: _notifications)
            : _selectedIndex == 4
            ? ProfilePage(
                key: ValueKey(widget.profile.uid),
                profile: widget.profile,
                onLogout: () async {
                  final callback = widget.onLogout;
                  if (callback != null) {
                    await Future<void>.sync(callback);
                  }
                },
              )
            : Column(
                children: [
                  // Giữ vùng thanh trạng thái cùng màu đầu trang.
                  Container(
                    height: MediaQuery.of(context).padding.top,
                    color: AppTheme.navy,
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      color: AppTheme.navy,
                      onRefresh: _loadSchedule,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: Column(
                          children: [
                            HomeHeader(fullName: widget.profile.fullName),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              child: _isAdmin
                                  ? _buildAdminContent()
                                  : _buildLiveSchedule(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: ColoredBox(
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: ColoredBox(
              color: const Color(0xFFF4F5FB),
              child: MainBottomNavigation(
                role: widget.profile.role,
                selectedIndex: _selectedIndex,
                onHome: () {
                  setState(() => _selectedIndex = 0);
                  _loadSchedule();
                },
                onSchedule: _isAdmin
                    ? null
                    : () => setState(() => _selectedIndex = 1),
                onProfile: () {
                  FocusManager.instance.primaryFocus?.unfocus();

                  setState(() {
                    _selectedIndex = 4;
                  });
                },
                onAttendance: _isAdmin
                    ? null
                    : () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        setState(() => _selectedIndex = 2);
                      },
                onNotifications: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() => _selectedIndex = 3);
                  _notifications.refresh();
                },
                hasUnreadNotifications: _notifications.unreadCount > 0,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdminContent() {
    const notices = [
      (title: 'Xin nghỉ · 261IS26A01', subtitle: 'Trần Hoàng Anh · 10:00'),
      (title: 'Xin nghỉ · 261IS24A01', subtitle: 'Nguyễn Thu Hà · 08:45'),
      (title: 'Đã gửi thông báo đổi phòng', subtitle: '261IS26A01 · 08:20'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Thông báo mới',
            style: AppTheme.text(
              16,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
          for (final notice in notices) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF0F8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notice.title,
                    style: AppTheme.text(
                      12,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notice.subtitle,
                    style: AppTheme.text(
                      12,
                      color: AppTheme.muted,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyContent() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        'Chưa có dữ liệu.',
        textAlign: TextAlign.center,
        style: AppTheme.text(14, color: AppTheme.muted),
      ),
    );
  }

  final _scheduleApi = ScheduleApi();

  List<ScheduleSlot> _liveSlots = [];

  bool _loadingSchedule = true;
  String? _scheduleError;

  Timer? _dayTimer;
  String _lastDaySeen = '';
  int _requestNumber = 0;

  String _vietnamDay() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));

    String two(int value) => value.toString().padLeft(2, '0');

    return '${now.year}-${two(now.month)}-${two(now.day)}';
  }

  @override
  void initState() {
    super.initState();

    // AdminShell owns its notification store, observers and API loading.
    if (_isAdmin) return;

    _notifications = NotificationStore(widget.profile.uid);
    _notifications.addListener(_onNotificationsChanged);
    WidgetsBinding.instance.addObserver(this);

    _lastDaySeen = _vietnamDay();
    _loadSchedule();

    // Chỉ tải lại khi sang ngày mới, không gọi API mỗi phút.
    _dayTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }

      final today = _vietnamDay();

      if (today != _lastDaySeen) {
        _lastDaySeen = today;
        _loadSchedule();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isAdmin && state == AppLifecycleState.resumed) {
      _lastDaySeen = _vietnamDay();
      _loadSchedule();
    }
  }

  @override
  void dispose() {
    _dayTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);

    if (!_isAdmin) {
      _notifications.removeListener(_onNotificationsChanged);
      _notifications.dispose();
    }

    super.dispose();
  }

  Future<void> _loadSchedule() async {
    if (!mounted || _isAdmin || _selectedIndex != 0) return;

    final requestNumber = ++_requestNumber;

    setState(() {
      _loadingSchedule = true;
      _scheduleError = null;
    });

    try {
      // Không truyền ngày cố định.
      // Backend tự xác định hôm nay theo giờ Việt Nam.
      final data = await _scheduleApi.getSchedule();
      final slots = _parseSchedule(data);

      if (!mounted || requestNumber != _requestNumber) {
        return;
      }

      setState(() {
        _liveSlots = slots;
        _loadingSchedule = false;
      });
    } catch (error) {
      debugPrint('Không tải được lịch: $error');

      if (!mounted || requestNumber != _requestNumber) {
        return;
      }

      setState(() {
        _loadingSchedule = false;
        _scheduleError = 'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.';
      });
    }
  }

  List<ScheduleSlot> _parseSchedule(Map<String, dynamic> data) {
    final rawShifts = data['shifts'];

    if (rawShifts is! List || rawShifts.length != 4) {
      throw const FormatException('Invalid schedule response.');
    }

    final shifts = <Map<String, dynamic>>[];

    for (final value in rawShifts) {
      if (value is! Map<String, dynamic>) {
        throw const FormatException('Invalid shift.');
      }

      shifts.add(value);
    }

    shifts.sort((a, b) => (a['shift'] as int).compareTo(b['shift'] as int));

    const lecturerTimes = [
      '07:30–09:30',
      '09:45–11:45',
      '13:00–15:00',
      '15:15–17:15',
    ];

    final result = <ScheduleSlot>[];

    for (var index = 0; index < shifts.length; index++) {
      final shiftData = shifts[index];
      final shift = shiftData['shift'];

      if (shift != index + 1) {
        throw const FormatException('Missing or duplicate shift.');
      }

      final lessons = shiftData['lessons'];

      if (lessons is! List) {
        throw const FormatException('Invalid lessons.');
      }

      final label = _isLecturer ? lecturerTimes[index] : 'Ca $shift';

      if (lessons.isEmpty) {
        result.add(ScheduleSlot(label: label));
        continue;
      }

      // Giữ tất cả buổi học nếu một ca có nhiều bản ghi.
      for (final value in lessons) {
        if (value is! Map<String, dynamic>) {
          throw const FormatException('Invalid lesson.');
        }

        final sectionCode = _requiredText(value['sectionCode']);

        final courseName = _requiredText(value['courseName']);

        final lecturerName = _requiredText(value['lecturerName']);

        final status = _requiredText(value['status']);
        final mode = _requiredText(value['deliveryMode']);

        final room = mode == 'online'
            ? 'Học online'
            : _requiredText(value['room']);

        final title = _isLecturer ? sectionCode : courseName;

        final subtitle = _isLecturer
            ? '$courseName · $room'
            : '$sectionCode · $room · $lecturerName';

        result.add(
          ScheduleSlot(
            label: label,
            title: status == 'cancelled' ? '[Đã hủy] $title' : title,
            subtitle: subtitle,
          ),
        );
      }
    }

    return result;
  }

  String _requiredText(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      throw const FormatException('Missing schedule field.');
    }

    return value;
  }

  Widget _buildLiveSchedule() {
    if (_loadingSchedule && _liveSlots.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator(color: AppTheme.navy)),
      );
    }

    if (_scheduleError != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              _scheduleError!,
              textAlign: TextAlign.center,
              style: AppTheme.text(14, color: AppTheme.muted),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _loadSchedule,
              child: Text(
                'Thử lại',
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
    }

    return Column(
      children: [
        if (_loadingSchedule) ...[
          const LinearProgressIndicator(
            color: AppTheme.navy,
            backgroundColor: AppTheme.pale,
          ),
          const SizedBox(height: 8),
        ],
        TodayScheduleCard(
          title: _isLecturer ? 'Lịch giảng dạy hôm nay' : 'Lịch học hôm nay',
          labelWidth: _isLecturer ? 78 : 28,
          slots: _liveSlots,
        ),
      ],
    );
  }
}
