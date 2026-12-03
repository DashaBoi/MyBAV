import 'package:mybav/core/localization/app_language.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:mybav/app/app_theme.dart';
import '../../auth/models/app_user.dart';
import '../models/profile_models.dart';
import '../services/profile_api.dart';
import '../profile_ui.dart';
import '../../results/screens/study_results_page.dart';
import '../../progress/screens/curriculum_progress_page.dart';
import '../../lecturers/screens/lecturers_page.dart';
import '../../registration/screens/registration_page.dart';
import 'change_password_form.dart';
import 'profile_policy_view.dart';

enum _ProfileView {
  overview,
  settings,
  password,
  policy,
  results,
  progress,
  lecturers,
  registration,
}

class ProfilePage extends StatefulWidget {
  final AppUser profile;
  final FutureOr<void> Function() onLogout;
  final VoidCallback? onResults,
      onRegistration,
      onLecturers,
      onSwap,
      onProgress;
  const ProfilePage({
    super.key,
    required this.profile,
    required this.onLogout,
    this.onResults,
    this.onRegistration,
    this.onLecturers,
    this.onSwap,
    this.onProgress,
  });
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  _ProfileView _view = _ProfileView.overview;
  VoidCallback? _registrationBack;
  VoidCallback? _lecturerBack;
  AccountProfile? _detail;
  AccountSettings _settings = const AccountSettings();
  bool _loading = true,
      _failed = false,
      _saving = false,
      _childBusy = false,
      _loggingOut = false;
  String _version = '—';
  bool get _student => widget.profile.role == 'student';
  bool get _busy => _saving || _childBusy || _loggingOut;
  String tr(String vi, String en) => profileText(_settings.language, vi, en);
  @override
  void initState() {
    super.initState();
    _load();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
    } catch (_) {
      /* Keep unknown version explicit. */
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final detail = await ProfileApi(widget.profile.uid).get();
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _settings = detail.settings;
        _loading = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  Future<bool> _saveSettings(AccountSettings next) async {
    if (_busy) return false;
    setState(() => _saving = true);
    try {
      final saved = await ProfileApi(widget.profile.uid).save(next);
      if (!mounted) return false;
      setState(() => _settings = saved);
      return true;
    } catch (_) {
      if (mounted)
        profileNotice(
          context,
          tr(
            'Không thể lưu cài đặt. Vui lòng thử lại.',
            'Could not save settings. Please try again.',
          ),
        );
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _go(_ProfileView next) {
    if (!_busy) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _view = next);
    }
  }

  void _feature(String title, VoidCallback? callback) {
    if (callback != null) {
      callback();
    } else {
      profileNotice(
        context,
        tr(
          '$title sẽ được bổ sung trong phần tiếp theo.',
          '$title will be available in a future update.',
        ),
      );
    }
  }

  Future<void> _logout() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: AppTheme.navy.withValues(alpha: .6),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF1D6),
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 23,
                  height: 23,
                  child: profileIcon('logout_dialog', 23),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr('Đăng xuất?', 'Sign out?'),
                style: AppTheme.text(
                  18,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  'Bạn sẽ cần đăng nhập lại để tiếp tục sử dụng ứng dụng.',
                  'You will need to sign in again to use the app.',
                ),
                textAlign: TextAlign.center,
                style: AppTheme.text(13, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: profileAction(
                      tr('Hủy', 'Cancel'),
                      () => Navigator.pop(ctx, false),
                      outlined: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: profileAction(
                      tr('Đăng xuất', 'Sign out'),
                      () => Navigator.pop(ctx, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _loggingOut = true);
    try {
      // Reuse the app's existing sign-out and role-selection navigation.
      await Future<void>.sync(widget.onLogout);
    } catch (_) {
      if (mounted)
        profileNotice(
          context,
          tr(
            'Không thể đăng xuất. Vui lòng thử lại.',
            'Could not sign out. Please try again.',
          ),
        );
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  Widget _row(
    String icon,
    String title, {
    VoidCallback? onTap,
    Widget? trailing,
    bool last = false,
    bool underlined = false,
    double iconSize = 22,
  }) => Material(
    color: Colors.white,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: AppTheme.pale)),
        ),
        child: Row(
          children: [
            profileIcon(icon, iconSize),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style:
                    AppTheme.text(
                      14,
                      color: AppTheme.navy,
                      weight: FontWeight.w600,
                    ).copyWith(
                      decoration: underlined
                          ? TextDecoration.underline
                          : TextDecoration.none,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? profileIcon('chevron', 16),
          ],
        ),
      ),
    ),
  );
  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      title,
      style: AppTheme.text(12, color: AppTheme.muted, weight: FontWeight.w600),
    ),
  );

  String get _initials {
    final parts = widget.profile.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((v) => v.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts
        .skip(parts.length > 1 ? parts.length - 2 : 0)
        .map((v) => String.fromCharCode(v.runes.first))
        .join()
        .toUpperCase();
  }

  Widget _overview() {
    final detail = _detail;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppTheme.navy,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.yellow, width: 3),
                  ),
                  child: Text(
                    _initials,
                    style: AppTheme.text(
                      22,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.profile.fullName,
                        style: AppTheme.text(
                          18,
                          color: _student ? Colors.white : AppTheme.yellow,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (_student)
                        Text(
                          '${tr('MSV', 'Student ID')}: ${detail?.studentCode ?? '—'}',
                          style: AppTheme.text(12),
                        ),
                      Text(
                        _student
                            ? [
                                detail?.programCode,
                                detail?.cohortClassCode,
                              ].whereType<String>().join(' · ')
                            : detail?.department ??
                                  tr(
                                    widget.profile.role == 'admin'
                                        ? 'Quản trị viên'
                                        : 'Giảng viên',
                                    widget.profile.role == 'admin'
                                        ? 'Administrator'
                                        : 'Lecturer',
                                  ),
                        style: AppTheme.text(
                          12,
                          color: Colors.white.withValues(alpha: .85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_student)
            Stack(
              children: [
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 36,
                  child: ColoredBox(color: AppTheme.navy),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _progress(detail),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loading)
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_failed) ...[
                  Text(
                    tr(
                      'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
                      'Something went wrong. Please try again later.',
                    ),
                    style: AppTheme.text(13, color: AppTheme.muted),
                  ),
                  TextButton(
                    onPressed: _load,
                    child: Text(tr('Thử lại', 'Retry')),
                  ),
                ],
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Column(
                    children: [
                      if (_student) ...[
                        _row(
                          'results',
                          tr('Kết quả học tập', 'Academic results'),
                          iconSize: 20,
                          onTap: () => _go(_ProfileView.results),
                        ),
                        _row(
                          'registration',
                          tr('Đăng ký học phần', 'Course registration'),
                          iconSize: 20,
                          onTap: () => _go(_ProfileView.registration),
                        ),
                        _row(
                          'lecturers',
                          tr('Đội ngũ giảng viên', 'Lecturers'),
                          iconSize: 20,
                          onTap: () => _go(_ProfileView.lecturers),
                        ),
                        _row(
                          'swap',
                          tr('Sàn đổi lớp', 'Class exchange'),
                          iconSize: 20,
                          onTap: () => _feature(
                            tr('Sàn đổi lớp', 'Class exchange'),
                            widget.onSwap,
                          ),
                        ),
                      ],
                      _row(
                        'settings',
                        tr('Cài đặt', 'Settings'),
                        iconSize: 20,
                        last: true,
                        onTap: () => _go(_ProfileView.settings),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_student) _logoutButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress(AccountProfile? detail) {
    final completed = detail?.completedCredits, total = detail?.requiredCredits;
    final hasProgress = completed != null && total != null && total > 0;
    final subtitle = [
      detail?.curriculumName,
      detail?.department,
    ].whereType<String>().join(' · ');
    return Material(
      color: Colors.white,
      elevation: 4,
      shadowColor: AppTheme.navy.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _go(_ProfileView.progress),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Tiến độ chương trình đào tạo', 'Curriculum progress'),
                      style: AppTheme.text(
                        13,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${completed ?? '—'} / ${total ?? '—'} ${tr('TC', 'cr')}',
                    style: AppTheme.text(
                      12,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  // ignore: unnecessary_non_null_assertion
                  value: hasProgress
                      ? (completed / total!).clamp(0, 1).toDouble()
                      : 0,
                  backgroundColor: AppTheme.pale,
                  color: AppTheme.yellow,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle.isEmpty
                    ? tr(
                        'Chưa có thông tin chương trình đào tạo.',
                        'No curriculum information yet.',
                      )
                    : subtitle,
                style: AppTheme.text(10, color: AppTheme.muted),
              ),
              if (!hasProgress && !_loading)
                Text(
                  tr(
                    'Chưa có dữ liệu tín chỉ tích lũy.',
                    'Earned credit data is not available yet.',
                  ),
                  style: AppTheme.text(10, color: AppTheme.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logoutButton() => SizedBox(
    height: 48,
    child: OutlinedButton(
      onPressed: _busy ? null : _logout,
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: AppTheme.navy),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          profileIcon('logout', 18),
          const SizedBox(width: 8),
          Text(
            _loggingOut
                ? tr('Đang đăng xuất…', 'Signing out…')
                : tr('Đăng xuất', 'Sign out'),
            style: AppTheme.text(
              13,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _chooseLanguage() async {
    if (_busy || _loading || _failed) return;
    var chosen = _settings.language;
    final language = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: AppTheme.navy.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 16),
                Text(
                  tr('Ngôn ngữ', 'Language'),
                  style: AppTheme.text(
                    18,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(
                  tr(
                    'Chọn ngôn ngữ hiển thị của ứng dụng',
                    'Choose a display language',
                  ),
                  style: AppTheme.text(12, color: AppTheme.muted),
                ),
                const SizedBox(height: 12),
                for (final code in ['vi', 'en'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: chosen == code
                              ? AppTheme.navy
                              : const Color(0xFFDCDCE2),
                          width: chosen == code ? 2 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => update(() => chosen = code),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      code == 'vi' ? 'Tiếng Việt' : 'English',
                                      style: AppTheme.text(
                                        14,
                                        color: AppTheme.navy,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      code == 'vi' ? 'Vietnamese' : 'Tiếng Anh',
                                      style: AppTheme.text(
                                        12,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 22,
                                height: 22,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: chosen == code
                                        ? AppTheme.navy
                                        : const Color(0xFFDCDCE2),
                                    width: 2,
                                  ),
                                ),
                                child: chosen == code
                                    ? const DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: AppTheme.navy,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                profileAction(
                  tr('Áp dụng', 'Apply'),
                  () => Navigator.pop(ctx, chosen),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || language == null || language == _settings.language) return;
    if (await _saveSettings(_settings.copyWith(language: language)) &&
        mounted) {
      profileNotice(context, tr('Đã lưu ngôn ngữ.', 'Language saved.'));
      AppLanguage.set(language);
    }
  }

  Widget _settingsView() => Column(
    children: [
      ProfileHeader(
        tr('Cài đặt', 'Settings'),
        onBack: _busy ? null : () => _go(_ProfileView.overview),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _section(
                tr(
                  _student ? 'Tài khoản' : 'Cài đặt chung',
                  _student ? 'Account' : 'General settings',
                ),
              ),
              profileCard([
                _row(
                  'lock',
                  tr('Đổi mật khẩu', 'Change password'),
                  underlined: _student,
                  onTap: _busy ? null : () => _go(_ProfileView.password),
                ),
                _row(
                  'language',
                  tr('Ngôn ngữ', 'Language'),
                  underlined: _student,
                  last: true,
                  onTap: _busy || _loading || _failed ? null : _chooseLanguage,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _settings.language == 'en' ? 'English' : 'Tiếng Việt',
                        style: AppTheme.text(
                          12,
                          color: AppTheme.muted,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      profileIcon('chevron', 16),
                    ],
                  ),
                ),
              ]),
              if (_student) ...[
                _section(tr('Thông báo', 'Notifications')),
                profileCard([
                  _preference(
                    'bell',
                    tr('Thông báo chung', 'General notifications'),
                    _settings.generalNotifications,
                    (v) => _settings.copyWith(generalNotifications: v),
                  ),
                  _preference(
                    'clock',
                    tr('Thông báo nhắc lịch học', 'Class reminders'),
                    _settings.scheduleReminders,
                    (v) => _settings.copyWith(scheduleReminders: v),
                  ),
                  _preference(
                    'changes',
                    tr('Thông báo thay đổi lớp học', 'Class changes'),
                    _settings.classChanges,
                    (v) => _settings.copyWith(classChanges: v),
                    last: true,
                  ),
                ]),
              ],
              _section(tr('Thông tin', 'Information')),
              profileCard([
                _row(
                  'info',
                  tr('Phiên bản', 'Version'),
                  underlined: _student,
                  last: !_student,
                  trailing: Text(
                    _version,
                    style: AppTheme.text(
                      12,
                      color: AppTheme.muted,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_student)
                  _row(
                    'policy',
                    tr('Điều khoản & chính sách', 'Terms & policies'),
                    underlined: true,
                    last: true,
                    onTap: _busy ? null : () => _go(_ProfileView.policy),
                  ),
              ]),
              if (!_student) ...[const SizedBox(height: 20), _logoutButton()],
              if (_saving)
                Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    ],
  );
  Widget _preference(
    String icon,
    String label,
    bool value,
    AccountSettings Function(bool) change, {
    bool last = false,
  }) => _row(
    icon,
    label,
    last: last,
    underlined: true,
    trailing: SizedBox(
      width: 48,
      height: 28,
      child: FittedBox(
        child: Switch(
          value: value,
          activeTrackColor: AppTheme.yellow,
          activeThumbColor: Colors.white,
          inactiveTrackColor: const Color(0xFFDCDCE2),
          inactiveThumbColor: Colors.white,
          onChanged: _busy || _loading || _failed
              ? null
              : (v) => _saveSettings(change(v)),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _view == _ProfileView.overview && !_busy,
    onPopInvokedWithResult: (didPop, result) {
      if (didPop || _busy) return;
      if (_view == _ProfileView.registration && _registrationBack != null) {
        _registrationBack!();
        return;
      }
      if (_view == _ProfileView.lecturers && _lecturerBack != null) {
        _lecturerBack!();
        return;
      }
      _go(
        _view == _ProfileView.password || _view == _ProfileView.policy
            ? _ProfileView.settings
            : _ProfileView.overview,
      );
    },
    child: ColoredBox(
      color: AppTheme.navy,
      child: SafeArea(
        bottom: false,
        child: ColoredBox(
          color: profileBackground,
          child: switch (_view) {
            _ProfileView.overview => _overview(),
            _ProfileView.settings => _settingsView(),
            _ProfileView.password => ChangePasswordForm(
              ownerUid: widget.profile.uid,
              language: _settings.language,
              onBack: () => _go(_ProfileView.settings),
              onBusy: (busy) {
                if (mounted) setState(() => _childBusy = busy);
              },
            ),
            _ProfileView.policy => ProfilePolicyView(
              language: _settings.language,
              version: _version,
              onBack: () => _go(_ProfileView.settings),
            ),
            _ProfileView.results => StudyResultsPage(
              ownerUid: widget.profile.uid,
              language: _settings.language,
              onBack: () {
                _go(_ProfileView.overview);
                _load();
              },
            ),
            _ProfileView.lecturers => LecturersPage(
              ownerUid: widget.profile.uid,
              language: _settings.language,
              onBack: () => _go(_ProfileView.overview),
              onBackHandlerChanged: (handler) {
                _lecturerBack = handler;
              },
            ),
            _ProfileView.registration => RegistrationPage(
              ownerUid: widget.profile.uid,
              language: _settings.language,
              onBack: () {
                _go(_ProfileView.overview);
                _load();
              },
              onBackHandlerChanged: (handler) {
                _registrationBack = handler;
              },
              onBusy: (busy) {
                if (mounted) {
                  setState(() => _childBusy = busy);
                }
              },
            ),
            _ProfileView.progress => CurriculumProgressPage(
              ownerUid: widget.profile.uid,
              language: _settings.language,
              onBack: () {
                _go(_ProfileView.overview);
                _load();
              },
            ),
          },
        ),
      ),
    ),
  );
}
