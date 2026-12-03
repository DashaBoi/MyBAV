import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../../lecturers/services/lecturer_search.dart';
import '../models/registration_models.dart';
import '../services/registration_api.dart';
import 'registration_text.dart';
import 'registration_preview.dart';
import 'registration_allocation_view.dart';

class RegistrationPage extends StatefulWidget {
  final String ownerUid, language;
  final VoidCallback onBack;
  final ValueChanged<VoidCallback?>? onBackHandlerChanged;
  final ValueChanged<bool>? onBusy;
  const RegistrationPage({
    super.key,
    required this.ownerUid,
    required this.language,
    required this.onBack,
    this.onBackHandlerChanged,
    this.onBusy,
  });
  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage>
    with WidgetsBindingObserver {
  Timer? _phaseTimer;
  String _flow = '';
  final _asked = <String>{};
  final _shownResults = <String>{};
  bool _promptOpen = false;
  RegistrationSection? _reasonSection;
  final _search = TextEditingController();
  RegistrationPageData? _data;
  String? _term;
  bool _loading = true, _failed = false, _busy = false, _mine = false;
  int _version = 0;
  String tr(String vi, String en) => profileText(widget.language, vi, en);
  String message(String code) =>
      registrationMessage(code, widget.language == 'en');
  String name(RegistrationSection s) =>
      widget.language == 'en' && s.courseNameEn.isNotEmpty
      ? s.courseNameEn
      : s.courseName;
  @override
  void initState() {
    super.initState();
    _search.addListener(_query);
    WidgetsBinding.instance.addObserver(this);
    _phaseTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (mounted && !_busy && !_loading && !_promptOpen && _flow.isEmpty)
        _load();
    });
    widget.onBackHandlerChanged?.call(_back);
    _load();
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.onBackHandlerChanged?.call(null);
    _search.removeListener(_query);
    _search.dispose();
    super.dispose();
  }

  void _query() {
    if (mounted) setState(() {});
  }

  void _back() {
    if (_busy) return;
    if (_flow.isNotEmpty) {
      setState(() => _flow = '');
      _promptNext();
      return;
    }
    widget.onBack();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy && !_promptOpen) _load();
  }

  void _promptNext() {
    if (!mounted ||
        _busy ||
        _promptOpen ||
        _flow.isNotEmpty ||
        _data?.policy.phase != 'feedback')
      return;
    final pending = _data!.sections
        .where((s) => s.canRespond && !_asked.contains(s.enrollmentId))
        .toList();
    if (pending.isEmpty) return;
    final section = pending.first;
    _asked.add(section.enrollmentId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_busy && _flow.isEmpty) _respond(section);
    });
  }

  @override
  void didUpdateWidget(covariant RegistrationPage old) {
    super.didUpdateWidget(old);
    if (old.ownerUid != widget.ownerUid) {
      _asked.clear();
      _shownResults.clear();
      _flow = '';
      _data = null;
      _term = null;
      _mine = false;
      _search.clear();
      _load();
    }
  }

  Future<void> _load() async {
    final version = ++_version;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await RegistrationApi(widget.ownerUid).get(_term);
      if (mounted && version == _version)
        setState(() {
          _data = data;
          _term = data.selectedTermId;
          _loading = false;
          if (data.allocationResults.isNotEmpty &&
              data.policy.phase == 'supplemental') {
            final key =
                data.allocationResults.map((r) => r.runId).toSet().toList()
                  ..sort();
            if (_shownResults.add(key.join('|'))) _flow = 'results';
          }
        });
      _promptNext();
    } catch (_) {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  Future<void> _mutate(
    RegistrationSection section,
    String action, {
    bool? continueStudying,
    String? reason,
    String? reasonText,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    widget.onBusy?.call(true);
    try {
      final code = await RegistrationApi(widget.ownerUid).command(
        section.id,
        action,
        continueStudying: continueStudying,
        reason: reason,
        reasonText: reasonText,
      );
      if (!mounted) return;
      if (action == 'respond')
        setState(() => _flow = 'sent');
      else
        profileNotice(context, message(code));
      await _load();
    } catch (e) {
      if (!mounted) return;
      profileNotice(
        context,
        message(e is RegistrationFailure ? e.code : 'SYSTEM_ERROR'),
      );
      await _load();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusy?.call(false);
      }
    }
  }

  String phase(String value) => switch (value) {
    'trial' => tr('Học thử', 'Trial'),
    'supplemental' => tr('Bổ sung', 'Supplemental'),
    'official' => tr('Chính thức', 'Official'),
    'feedback' => tr('Phản hồi', 'Feedback'),
    _ => tr('Chính thức', 'Official'),
  };
  String state(RegistrationSection s) => switch (s.enrollmentStatus) {
    'trial' => tr('Đang học thử', 'Trial registered'),
    'official' => tr('Chính thức', 'Official'),
    'pending_allocation' => tr('Chờ xếp lớp', 'Awaiting allocation'),
    'not_allocated' => tr('Không được xếp lớp', 'Not allocated'),
    'cancelled' => tr('Lớp bị hủy', 'Cancelled'),
    'withdrawn' =>
      s.continuationResponse == 'expired'
          ? tr('Quá hạn phản hồi', 'Feedback expired')
          : tr('Đã hủy', 'Withdrawn'),
    _ => '',
  };
  String shortReason(String code) => switch (code) {
    'ALLOCATION_LOST_CLASS' => tr('Chọn lớp khác', 'Choose another'),
    'ALLOCATION_PENDING' => tr('Đang xếp lớp', 'Allocating'),
    'REGISTRATION_CLOSED' => tr('Chưa mở', 'Closed'),
    'SECTION_CLOSED' => tr('Chưa mở', 'Closed'),
    'DUPLICATE_COURSE' => tr('Đã có lớp', 'Class selected'),
    'SCHEDULE_CONFLICT' => tr('Trùng lịch', 'Conflict'),
    'SECTION_FULL' => tr('Đã đầy', 'Full'),
    'PREREQUISITE_MISSING' => tr('Thiếu tiên quyết', 'Prerequisite'),
    'ALREADY_PASSED' => tr('Đã đạt', 'Passed'),
    'MAX_CREDITS' => tr('Vượt tín chỉ', 'Credit limit'),
    _ => tr('Chưa đủ điều kiện', 'Unavailable'),
  };
  String day(String value) {
    final d = DateTime.parse(value);
    return widget.language == 'en'
        ? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]
        : d.weekday == 7
        ? 'CN'
        : 'Thứ ${d.weekday + 1}';
  }

  String schedule(RegistrationSection s) {
    final items = s.lessons
        .map((l) => '${day(l.date)} · ${tr('Ca', 'Period')} ${l.shift}')
        .toSet();
    return items.isEmpty
        ? tr('Chưa có lịch học', 'Schedule unavailable')
        : items.take(4).join(' - ');
  }

  String rounds(RegistrationSection s) =>
      s.rounds.isEmpty ? '' : '${tr('Đợt', 'Round')} ${s.rounds.join(', ')}';
  String deadline(DateTime? value) {
    if (value == null) return '—';
    final d = value.toUtc().add(const Duration(hours: 7));
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${d.day}/${d.month}/${d.year}';
  }

  Future<void> _chooseTerm() async {
    if (_busy) return;
    final data = _data;
    if (data == null) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                tr('Chọn học kỳ', 'Choose semester'),
                style: AppTheme.text(
                  20,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              for (final t in data.terms)
                ListTile(
                  title: Text(
                    '${t.academicYear} · ${t.semester == 3 ? tr('Hè', 'Summer') : '${tr('HK', 'Semester')} ${t.semester}'}',
                    style: AppTheme.text(
                      14,
                      color: t.id == _term ? Colors.white : AppTheme.navy,
                      weight: FontWeight.w600,
                    ),
                  ),
                  tileColor: t.id == _term ? AppTheme.navy : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () => Navigator.pop(ctx, t.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null && selected != _term) {
      setState(() => _term = selected);
      await _load();
    }
  }

  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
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
            textAlign: TextAlign.left,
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
  Future<void> _confirm(RegistrationSection s) async {
    if (_busy || !s.canRegister) return;
    final data = _data!;
    final trial = data.policy.phase == 'trial';
    final accepted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(width: 40, height: 4, color: AppTheme.pale),
              ),
              const SizedBox(height: 16),
              Text(
                trial
                    ? tr('Đăng ký học thử', 'Trial registration')
                    : tr(
                        'Xác nhận đăng ký bổ sung',
                        'Confirm supplemental registration',
                      ),
                style: AppTheme.text(
                  20,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${s.courseCode} · ${name(s)}',
                style: AppTheme.text(13, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.pale,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.sectionCode} · ${rounds(s)}',
                            style: AppTheme.text(
                              14,
                              color: AppTheme.navy,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${s.enrolled}/${s.capacity}',
                          style: AppTheme.text(
                            14,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      schedule(s),
                      style: AppTheme.text(12, color: AppTheme.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: profileBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _infoRow(
                      tr('Tín chỉ hiện tại', 'Current credits'),
                      '${data.selectedCredits} ${tr('TC', 'cr')}',
                    ),
                    const Divider(height: 1, color: AppTheme.pale),
                    _infoRow(
                      tr('Số tín chỉ', 'Course credits'),
                      '${s.credits} ${tr('TC', 'cr')}',
                    ),
                    const Divider(height: 1, color: AppTheme.pale),
                    _infoRow(
                      tr(
                        'Tổng TC sau khi đăng ký',
                        'Credits after registration',
                      ),
                      '${data.selectedCredits + s.credits} / ${data.policy.maxCredits ?? '—'} ${tr('TC', 'cr')}',
                    ),
                  ],
                ),
              ),
              if (trial) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1D6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: Center(
                          child: SvgPicture.asset(
                            'assets/icons/registration/info.svg',
                            width: 15.5,
                            height: 15.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tr(
                            'Học thử trong tuần đầu của lớp. Bạn cần phản hồi học tiếp đúng hạn. Mỗi học phần chỉ giữ một lớp.',
                            'Trial study takes place in the first week. Respond by the deadline. Only one class per course can be reserved.',
                          ),
                          style: AppTheme.text(12, color: AppTheme.navy),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              profileAction(
                trial
                    ? tr('Đăng ký học thử', 'Register for trial')
                    : tr('Xác nhận đăng ký', 'Confirm registration'),
                () => Navigator.pop(ctx, true),
              ),
              const SizedBox(height: 8),
              profileAction(
                tr('Hủy', 'Cancel'),
                () => Navigator.pop(ctx, false),
                outlined: true,
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && accepted == true) await _mutate(s, 'register');
  }

  Future<void> _withdraw(RegistrationSection s) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          tr('Hủy đăng ký?', 'Withdraw registration?'),
          style: AppTheme.text(
            18,
            color: AppTheme.navy,
            weight: FontWeight.w700,
          ),
        ),
        content: Text(
          '${s.sectionCode} · ${name(s)}',
          style: AppTheme.text(14, color: AppTheme.navy),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Quay lại', 'Back')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Hủy đăng ký', 'Withdraw')),
          ),
        ],
      ),
    );
    if (mounted && accepted == true) await _mutate(s, 'withdraw');
  }

  Future<void> _respond(RegistrationSection s) async {
    if (_busy || _promptOpen) return;
    _promptOpen = true;
    _asked.add(s.enrollmentId);
    final answer = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1D6),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: SvgPicture.asset(
                    'assets/icons/registration/trial_end.svg',
                    width: 28,
                    height: 28,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr('Hết tuần học thử', 'Trial continuation'),
                textAlign: TextAlign.center,
                style: AppTheme.text(
                  20,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  'Bạn có muốn học tiếp lớp này không?',
                  'Would you like to continue this class?',
                ),
                textAlign: TextAlign.center,
                style: AppTheme.text(14, color: AppTheme.navy),
              ),
              const SizedBox(height: 12),
              Text(
                '${name(s)}\n${s.sectionCode}\n${schedule(s)}',
                style: AppTheme.text(
                  14,
                  color: AppTheme.navy,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              profileAction(
                tr('Có, học tiếp', 'Yes, continue'),
                () => Navigator.pop(ctx, true),
              ),
              const SizedBox(height: 8),
              profileAction(
                tr('Không', 'No'),
                () => Navigator.pop(ctx, false),
                outlined: true,
              ),
              const SizedBox(height: 12),
              Text(
                '${tr('Hạn phản hồi', 'Deadline')}: ${deadline(_data!.policy.feedbackClosesAt)}\n${tr('Quá hạn, hệ thống ghi nhận bạn không học tiếp.', 'No response by the deadline is treated as not continuing.')}',
                textAlign: TextAlign.center,
                style: AppTheme.text(12, color: AppTheme.muted),
              ),
            ],
          ),
        ),
      ),
    );
    _promptOpen = false;
    if (!mounted || answer == null) return;
    if (answer) {
      await _mutate(s, 'respond', continueStudying: true);
    } else {
      setState(() {
        _reasonSection = s;
        _flow = 'reason';
      });
    }
  }

  Widget _blockedCard(String title, String subtitle) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 6, bottom: 4),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: profileBackground,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTheme.text(
            13,
            color: AppTheme.navy,
            weight: FontWeight.w700,
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: AppTheme.text(11, color: AppTheme.muted, height: 1.35),
          ),
        ],
      ],
    ),
  );

  void _blocked(RegistrationSection section) {
    FocusManager.instance.primaryFocus?.unfocus();
    final prerequisite = section.blockedReason == 'PREREQUISITE_MISSING';
    final duplicate = section.blockedReason == 'DUPLICATE_COURSE';
    final missing = section.prerequisites.where((p) => !p.passed).toList();
    final completed = section.prerequisites.where((p) => p.passed).toList();
    final existing =
        _data?.sections
            .where(
              (s) =>
                  s.holds &&
                  s.courseId == section.courseId &&
                  s.id != section.id,
            )
            .toList() ??
        <RegistrationSection>[];
    String courseTitle(RegistrationPrerequisite p) =>
        '${p.courseCode} · ${widget.language == 'en' ? p.nameEn : p.name}';
    String conflictsSchedule(RegistrationConflict c) => c.lessons
        .map((l) => '${day(l.date)} · ${tr('Ca', 'Period')} ${l.shift}')
        .toSet()
        .join(' - ');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      color: AppTheme.pale,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      prerequisite
                          ? Icons.lock_outline
                          : duplicate
                          ? Icons.info_outline
                          : Icons.warning_amber_rounded,
                      size: 22,
                      color: prerequisite || duplicate
                          ? AppTheme.navy
                          : const Color(0xFFB3261E),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        prerequisite
                            ? tr(
                                'Chưa đủ điều kiện tiên quyết',
                                'Prerequisites not met',
                              )
                            : duplicate
                            ? tr(
                                'Không thể đăng ký hai lớp cùng môn',
                                'One class per course',
                              )
                            : tr('Lớp bị trùng lịch', 'Schedule conflict'),
                        style: AppTheme.text(
                          18,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (prerequisite) ...[
                  Text(
                    '${section.courseCode} · ${name(section)}',
                    style: AppTheme.text(
                      13,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${tr('Còn thiếu', 'Not completed')} (${missing.length})',
                    style: AppTheme.text(
                      12,
                      color: const Color(0xFFB3261E),
                      weight: FontWeight.w600,
                    ),
                  ),
                  for (final p in missing)
                    _blockedCard(
                      courseTitle(p),
                      '${p.credits} ${tr('TC', 'credits')}',
                    ),
                  if (section.prerequisites.isEmpty)
                    Text(
                      message(section.blockedReason),
                      style: AppTheme.text(12, color: AppTheme.muted),
                    ),
                  if (completed.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${tr('Đã hoàn thành', 'Completed')} (${completed.length})',
                      style: AppTheme.text(
                        12,
                        color: AppTheme.muted,
                        weight: FontWeight.w600,
                      ),
                    ),
                    for (final p in completed)
                      _blockedCard(
                        courseTitle(p),
                        '${p.credits} ${tr('TC', 'credits')}',
                      ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      'Phải có kết quả đã đạt học phần tiên quyết. Đăng ký học phần đó chưa được tính là hoàn thành.',
                      'A passed prerequisite result is required. Enrolling in that course does not count as completion.',
                    ),
                    style: AppTheme.text(
                      11,
                      color: AppTheme.muted,
                      height: 1.4,
                    ),
                  ),
                ] else ...[
                  Text(
                    tr('Lớp bạn chọn', 'Selected class'),
                    style: AppTheme.text(12, color: AppTheme.muted),
                  ),
                  _blockedCard(
                    name(section),
                    '${section.sectionCode} · ${rounds(section)}\n${schedule(section)}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    duplicate
                        ? tr('Bạn đã đăng ký lớp', 'You already selected')
                        : tr('Trùng với', 'Conflicts with'),
                    style: AppTheme.text(12, color: AppTheme.muted),
                  ),
                  if (duplicate)
                    for (final held in existing)
                      _blockedCard(
                        name(held),
                        '${held.sectionCode} · ${rounds(held)}\n${schedule(held)}',
                      ),
                  if (!duplicate)
                    for (final conflict in section.conflicts)
                      _blockedCard(
                        widget.language == 'en'
                            ? conflict.courseNameEn
                            : conflict.courseName,
                        '${conflict.sectionCode}\n${conflictsSchedule(conflict)}',
                      ),
                  if ((duplicate && existing.isEmpty) ||
                      (!duplicate && section.conflicts.isEmpty))
                    Text(
                      message(section.blockedReason),
                      style: AppTheme.text(12, color: AppTheme.muted),
                    ),
                  if (duplicate)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        tr(
                          'Mỗi học phần chỉ được giữ một lớp trong cùng học kỳ. Nếu muốn chọn lớp khác, hãy hủy lớp hiện tại khi còn được phép.',
                          'Only one class per course is allowed in a semester. Withdraw the current class first, if withdrawal is still allowed.',
                        ),
                        style: AppTheme.text(
                          11,
                          color: AppTheme.muted,
                          height: 1.4,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      tr('Đã hiểu', 'Understood'),
                      style: AppTheme.text(14, weight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _detail(RegistrationSection s) {
    if (!s.holds &&
        {
          'SCHEDULE_CONFLICT',
          'PREREQUISITE_MISSING',
          'DUPLICATE_COURSE',
        }.contains(s.blockedReason)) {
      _blocked(s);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('Chi tiết lớp', 'Class details'),
                  style: AppTheme.text(
                    20,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${s.courseCode} · ${name(s)}',
                  style: AppTheme.text(
                    18,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
                _infoRow(tr('Lớp', 'Class'), '${s.sectionCode} · ${rounds(s)}'),
                _infoRow(
                  tr('Giảng viên', 'Lecturer'),
                  s.lecturerName.isEmpty ? '—' : s.lecturerName,
                ),
                _infoRow(
                  tr('Đơn vị', 'Department'),
                  s.department.isEmpty ? '—' : s.department,
                ),
                if (s.publicEmail.isNotEmpty) _infoRow('Email', s.publicEmail),
                _infoRow(tr('Lịch học', 'Schedule'), schedule(s)),
                if (s.description.isNotEmpty || s.descriptionEn.isNotEmpty)
                  Text(
                    widget.language == 'en' && s.descriptionEn.isNotEmpty
                        ? s.descriptionEn
                        : s.description,
                    style: AppTheme.text(13, color: AppTheme.muted),
                  ),
                if (s.blockedReason.isNotEmpty && !s.holds)
                  Text(
                    message(s.blockedReason),
                    style: AppTheme.text(12, color: const Color(0xFFB3261E)),
                  ),
                const SizedBox(height: 16),
                if (s.canWithdraw) ...[
                  profileAction(tr('Hủy đăng ký', 'Withdraw registration'), () {
                    Navigator.pop(ctx);
                    _withdraw(s);
                  }, outlined: true),
                  const SizedBox(height: 8),
                ],
                profileAction(
                  tr('Đóng', 'Close'),
                  () => Navigator.pop(ctx),
                  outlined: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _filters() async {
    if (_busy || _data == null) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('Tùy chọn đăng ký', 'Registration options'),
                style: AppTheme.text(
                  18,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tr('Chọn học kỳ', 'Choose semester'),
                  style: AppTheme.text(14, color: AppTheme.navy),
                ),
                subtitle: Text(
                  _data!.terms
                      .where((t) => t.id == _term)
                      .map(
                        (t) =>
                            '${t.academicYear} · ${t.semester == 3 ? tr('Hè', 'Summer') : '${tr('HK', 'Semester')} ${t.semester}'}',
                      )
                      .join(),
                  style: AppTheme.text(12, color: AppTheme.muted),
                ),
                trailing: const Icon(Icons.chevron_right, color: AppTheme.navy),
                onTap: () => Navigator.pop(ctx, 'term'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _mine
                      ? tr('Xem tất cả lớp', 'Show all classes')
                      : tr('Chỉ xem lớp đã đăng ký', 'Show registered classes'),
                  style: AppTheme.text(14, color: AppTheme.navy),
                ),
                trailing: Icon(
                  _mine ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: AppTheme.navy,
                ),
                onTap: () => Navigator.pop(ctx, 'mine'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'term') {
      await _chooseTerm();
    }
    if (action == 'mine') {
      setState(() => _mine = !_mine);
    }
  }

  Widget _section(RegistrationSection s) {
    final active = s.holds;
    final actionable = s.canRespond || s.canRegister;
    final background = active && !s.canRespond
        ? AppTheme.navy
        : actionable
        ? AppTheme.yellow
        : const Color(0xFFDCDCE2);
    final foreground = active && !s.canRespond
        ? Colors.white
        : actionable
        ? AppTheme.navy
        : const Color(0xFF5F6070);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: profileBackground,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _busy ? null : () => _detail(s),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(child: _classLabel(s)),
                const SizedBox(width: 8),
                Material(
                  color: background,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _busy
                        ? null
                        : s.canRespond
                        ? () => _respond(s)
                        : s.canRegister
                        ? () => _confirm(s)
                        : () => _detail(s),
                    child: Container(
                      width: 82,
                      constraints: const BoxConstraints(minHeight: 32),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 5,
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            s.canRespond
                                ? tr('Gửi phản hồi', 'Respond')
                                : active
                                ? state(s)
                                : s.canRegister
                                ? tr('Đăng ký', 'Register')
                                : shortReason(s.blockedReason),
                            textAlign: TextAlign.center,
                            style: AppTheme.text(
                              10,
                              color: foreground,
                              weight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                          if (!active)
                            Text(
                              '${s.enrolled}/${s.capacity}',
                              style: AppTheme.text(
                                8,
                                color: foreground,
                                height: 1.15,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _group(List<RegistrationSection> sections) {
    final s = sections.first;
    return profileCard([
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${s.courseCode} · ${name(s)}',
                    style: AppTheme.text(
                      13,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${s.credits} ${tr('TC', 'cr')}',
                  style: AppTheme.text(
                    11,
                    color: AppTheme.muted,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 64),
                  child: Text(
                    s.requirementType == 'elective'
                        ? tr('Tự chọn', 'Elective')
                        : tr('Bắt buộc', 'Required'),
                    textAlign: TextAlign.right,
                    style: AppTheme.text(
                      10,
                      color: const Color(0xFFB3261E),
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            for (final section in sections) _section(section),
          ],
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data != null && _flow == 'results')
      return RegistrationAllocationView(
        data: data,
        language: widget.language,
        onBack: _back,
        onSupplemental: () {
          setState(() => _flow = '');
        },
        onPreview: () =>
            showRegistrationPreview(context, data, widget.language),
      );
    if (_flow == 'sent')
      return RegistrationResponseSaved(
        language: widget.language,
        busy: _busy,
        onBack: () {
          setState(() => _flow = '');
          _promptNext();
        },
      );
    if (_flow == 'reason' && _reasonSection != null)
      return RegistrationStopReason(
        section: _reasonSection!,
        language: widget.language,
        schedule: schedule(_reasonSection!),
        rounds: rounds(_reasonSection!),
        busy: _busy,
        onBack: _back,
        onSubmit: (reason, text) => _mutate(
          _reasonSection!,
          'respond',
          continueStudying: false,
          reason: reason,
          reasonText: text,
        ),
      );
    final groups = <String, List<RegistrationSection>>{};
    for (final s in data?.sections ?? <RegistrationSection>[]) {
      if (_mine && !s.holds) continue;
      if (!lecturerMatches(_search.text, [
        s.courseCode,
        s.courseName,
        s.courseNameEn,
        s.sectionCode,
        s.lecturerName,
      ]))
        continue;
      groups.putIfAbsent(s.courseId, () => []).add(s);
    }
    return Column(
      children: [
        Container(
          height: 64,
          color: AppTheme.navy,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                onPressed: _busy ? null : _back,
                icon: profileIcon('back', 22),
              ),
              Expanded(
                child: Text(
                  tr('Đăng ký học phần', 'Course registration'),
                  style: AppTheme.text(16, weight: FontWeight.w700),
                ),
              ),
              if (data != null)
                Container(
                  margin: const EdgeInsets.only(left: 8, right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.yellow,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    phase(data.policy.phase),
                    style: AppTheme.text(
                      10,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (data != null && data.allocationResults.isNotEmpty)
          TextButton(
            onPressed: _busy ? null : () => setState(() => _flow = 'results'),
            child: Text(
              tr('Xem kết quả xếp lớp', 'View allocation results'),
              style: AppTheme.text(
                13,
                color: AppTheme.navy,
                weight: FontWeight.w700,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: SizedBox(
            height: 44,
            child: TextField(
              controller: _search,
              enabled: !_busy,
              autocorrect: false,
              enableSuggestions: false,
              style: AppTheme.text(12, color: AppTheme.navy),
              decoration: InputDecoration(
                isDense: true,
                hintText: tr(
                  'Tìm mã hoặc tên học phần',
                  'Search course code or name',
                ),
                hintStyle: AppTheme.text(11, color: AppTheme.hint),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.navy),
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 40,
                  minHeight: 40,
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(9),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: SvgPicture.asset(
                      'assets/icons/registration/search.svg',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _failed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          message('SYSTEM_ERROR'),
                          textAlign: TextAlign.center,
                          style: AppTheme.text(13, color: AppTheme.navy),
                        ),
                      ),
                      TextButton(
                        onPressed: _load,
                        child: Text(tr('Thử lại', 'Retry')),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _busy ? () async {} : _load,
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: [
                      if (_mine)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tr('Lớp đã đăng ký', 'Registered classes'),
                                  style: AppTheme.text(
                                    11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => setState(() => _mine = false),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Text(
                                    tr('Xem tất cả', 'Show all'),
                                    style: AppTheme.text(
                                      11,
                                      color: AppTheme.navy,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (data?.policy.phase == 'closed')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            message('REGISTRATION_CLOSED'),
                            style: AppTheme.text(11, color: AppTheme.muted),
                          ),
                        ),
                      if (data?.policy.phase == 'feedback')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            '${tr('Hạn phản hồi', 'Deadline')}: ${deadline(data!.policy.feedbackClosesAt)}',
                            style: AppTheme.text(11, color: AppTheme.muted),
                          ),
                        ),
                      if (groups.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Text(
                            tr(
                              'Không có lớp phù hợp trong mục này.',
                              'No matching classes in this view.',
                            ),
                            textAlign: TextAlign.center,
                            style: AppTheme.text(13, color: AppTheme.muted),
                          ),
                        ),
                      for (final group in groups.values) ...[
                        _group(group),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
        ),
        if (data != null)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${tr('Đã chọn', 'Selected')} ${data.selectedCredits} ${tr('TC', 'cr')}',
                        style: AppTheme.text(
                          12,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tr('Tối thiểu', 'Min')} ${data.policy.minCredits ?? '8'} · ${tr('Tối đa', 'Max')} ${data.policy.maxCredits ?? '20'} ${tr('TC/học kỳ', 'cr/semester')}',
                        style: AppTheme.text(9, color: AppTheme.muted),
                      ),
                      if (data.missingCredits > 0)
                        Text(
                          '${tr('Còn thiếu', 'Still need')} ${data.missingCredits} ${tr('TC', 'cr')}',
                          style: AppTheme.text(
                            9,
                            color: const Color(0xFFB3261E),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 100,
                  height: 42,
                  child: FilledButton(
                    onPressed: _busy
                        ? null
                        : () => showRegistrationPreview(
                            context,
                            data,
                            widget.language,
                          ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.yellow,
                      foregroundColor: AppTheme.navy,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      tr('Xem TKB', 'Schedule'),
                      style: AppTheme.text(
                        12,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _classLabel(RegistrationSection s) {
    final title =
        '${s.sectionCode}${s.rounds.isEmpty ? '' : ' · ${rounds(s)}'}';

    final titleStyle = AppTheme.text(
      11,
      color: AppTheme.navy,
      weight: FontWeight.w700,
      height: 1.25,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: title, style: titleStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);

        final width = painter.width;
        painter.dispose();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: titleStyle),
            const SizedBox(height: 2),
            SizedBox(
              width: 140,
              child: Text(
                schedule(s),
                softWrap: true,
                style: AppTheme.text(9.5, color: AppTheme.muted, height: 1.25),
              ),
            ),
          ],
        );
      },
    );
  }
}
