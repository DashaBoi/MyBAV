import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../auth/models/app_user.dart';
import '../../home/widgets/home_header.dart';
import '../../profile/profile_ui.dart';
import '../../profile/screens/profile_page.dart';
import '../../notifications/services/notification_store.dart';
import '../../notifications/screens/notifications_page.dart';
import '../../leave/screens/admin_teaching_leave_page.dart';
import '../../schedule/models/calendar_models.dart';
import '../../schedule/widgets/lesson_detail_sheet.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'admin_ui.dart';
import 'admin_classes_page.dart';
import 'admin_schedule_sheet.dart';
import 'admin_statistics_screen.dart';

/// Complete admin-only scaffold. Student and lecturer HomePage stay unchanged.
class AdminShell extends StatefulWidget {
  final AppUser profile;
  final FutureOr<void> Function() onLogout;
  const AdminShell({super.key, required this.profile, required this.onLogout});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> with WidgetsBindingObserver {
  late final AdminApi _api;
  late final NotificationStore _notices;
  AdminCatalog? _catalog;
  bool _loading = true;
  Object? _error;
  String? _term;
  int _index = 0, _version = 0;
  String get language => _catalog?.language ?? 'vi';
  String tr(String vi, String en) => profileText(language, vi, en);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _api = AdminApi(widget.profile.uid);
    _notices = NotificationStore(widget.profile.uid)..addListener(_badge);
    if (widget.profile.role == 'admin')
      _load();
    else {
      _loading = false;
      _error = const AdminException('ACCESS_DENIED');
    }
  }

  void _badge() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _version++;
    WidgetsBinding.instance.removeObserver(this);
    _notices.removeListener(_badge);
    _notices.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _index != 4) _load();
  }

  Future<void> _load() async {
    if (widget.profile.role != 'admin') return;
    final version = ++_version;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = await _api.catalog(termId: _term);
      if (!mounted || version != _version) return;
      setState(() {
        _catalog = catalog;
        _term = catalog.termId.isEmpty ? null : catalog.termId;
      });
    } catch (e) {
      if (mounted && version == _version) setState(() => _error = e);
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  void _select(int index) {
    if (_index == index) return;
    setState(() => _index = index);
    if (index != 4) _load();
    if (index == 3) _notices.refresh();
  }

  Future<void> _openRequests() async {
    _select(2);
  }

  @override
  Widget build(BuildContext context) => widget.profile.role != 'admin'
      ? Scaffold(
          body: adminFailure(
            const AdminException('ACCESS_DENIED'),
            language,
            () {},
          ),
        )
      : Scaffold(
          backgroundColor: AppTheme.navy,
          body: SafeArea(
            bottom: false,
            child: ColoredBox(
              color: profileBackground,
              child: Column(
                children: [
                  if (_loading && _catalog != null)
                    const LinearProgressIndicator(),
                  Expanded(
                    child: _index == 4
                        ? ProfilePage(
                            profile: widget.profile,
                            onLogout: widget.onLogout,
                          )
                        : _index == 3
                        ? NotificationsPage(
                            profile: widget.profile,
                            store: _notices,
                          )
                        : _index == 2
                        ? AdminTeachingLeavePage(
                            key: ValueKey('requests-$language'),
                            language: language,
                            onBack: () => _select(0),
                          )
                        : _catalog == null && _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _error != null
                        ? adminFailure(_error!, language, _load)
                        : _catalog == null
                        ? const SizedBox.shrink()
                        : _index == 1
                        ? AdminClassesPage(
                            catalog: _catalog!,
                            api: _api,
                            onRefresh: _load,
                            onTerm: (id) {
                              _term = id;
                              _load();
                            },
                          )
                        : _home(),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
              child: Row(
                children: [
                  _nav(0, Icons.home_outlined, tr('Trang chủ', 'Home')),
                  _nav(1, Icons.school_outlined, tr('Lớp học', 'Classes')),
                  _nav(
                    2,
                    Icons.assignment_outlined,
                    tr('Báo nghỉ', 'Absences'),
                  ),
                  _nav(
                    3,
                    Icons.notifications_outlined,
                    tr('Thông báo', 'Notifications'),
                    badge: _notices.unreadCount > 0,
                  ),
                  _nav(4, Icons.person_outline, tr('Tôi', 'Me')),
                ],
              ),
            ),
          ),
        );
  Widget _nav(int index, IconData icon, String label, {bool badge = false}) =>
      Expanded(
        child: InkWell(
          onTap: () => _select(index),
          child: SizedBox(
            height: 58,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      icon,
                      color: _index == index ? AppTheme.yellow : AppTheme.navy,
                      size: 26,
                    ),
                    if (badge)
                      Positioned(
                        top: -2,
                        right: -3,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppTheme.yellow,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: AppTheme.text(
                      9,
                      color: _index == index ? AppTheme.yellow : AppTheme.navy,
                      weight: _index == index
                          ? FontWeight.w700
                          : FontWeight.w500,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  Widget _home() {
    final c = _catalog!;
    final day = CalendarDay.fromJson({
      'date': c.today,
      'lessons': <Map<String, dynamic>>[],
    });
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          HomeHeader(fullName: c.fullName),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                profileAction(
                  tr('Danh sách lớp học phần',
                      'Browse classes'
                  ),
                  _openRequests,
                  outlined: true,
                ),
                const SizedBox(height: 8),
                profileAction(
                  tr(
                    'Báo nghỉ cần cập nhật lịch bù',
                    'Absences awaiting makeup schedules',
                  ),
                  _openRequests,
                  outlined: true,
                ),
                const SizedBox(height: 8),
                if (c.termId.isNotEmpty)
                  profileAction(
                    tr(
                      'Xem lịch theo lớp / giảng viên',
                      'Timetable by class / lecturer',
                    ),
                    () => showAdminSchedule(context, api: _api, catalog: c),
                    outlined: true,
                  ),
                const SizedBox(height: 8),
                profileAction(
                  tr('Thống kê', 'Semester statistics'),
                      () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AdminStatisticsScreen(),
                    ),
                  ),
                  outlined: true,
                ),
                const SizedBox(height: 20),
                Text(
                  tr('Lịch học hôm nay', 'Today’s lessons'),
                  style: AppTheme.text(
                    16,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                if (c.todayLessons.isEmpty)
                  Text(
                    tr('Không có lịch học hôm nay.', 'No lessons today.'),
                    style: AppTheme.text(13, color: AppTheme.muted),
                  ),
                for (final l in c.todayLessons)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await showLessonDetail(
                            context,
                            day,
                            l,
                            isLecturer: false,
                          );
                          if (mounted) await _load();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${l.sectionCode} · ${tr('Ca', 'Period')} ${l.shift}',
                                style: AppTheme.text(
                                  14,
                                  color: AppTheme.navy,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                l.courseName,
                                style: AppTheme.text(12, color: AppTheme.navy),
                              ),
                              Text(
                                '${l.lecturerName} · ${l.room}',
                                style: AppTheme.text(12, color: AppTheme.muted),
                              ),
                              if (l.cancelled)
                                Text(
                                  tr('Bị hủy', 'Cancelled'),
                                  style: AppTheme.text(
                                    11,
                                    color: AppTheme.error,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
