import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../models/curriculum_progress_models.dart';
import '../services/curriculum_progress_api.dart';

class CurriculumProgressPage extends StatefulWidget {
  final String ownerUid, language;
  final VoidCallback onBack;
  const CurriculumProgressPage({
    super.key,
    required this.ownerUid,
    required this.language,
    required this.onBack,
  });
  @override
  State<CurriculumProgressPage> createState() => _CurriculumProgressPageState();
}

class _CurriculumProgressPageState extends State<CurriculumProgressPage> {
  CurriculumProgress? _data;
  bool _loading = true, _failed = false, _initialized = false;
  int _version = 0;
  final Set<String> _expanded = {};
  String tr(String vi, String en) => profileText(widget.language, vi, en);
  String translated(String vi, String en) =>
      widget.language == 'en' && en.isNotEmpty ? en : vi;
  static const _soft = Color(0xFFF1F2FA),
      _red = Color(0xFFB3261E),
      _gray = Color(0xFFDCDCE2);
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CurriculumProgressPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerUid != widget.ownerUid) {
      _data = null;
      _expanded.clear();
      _initialized = false;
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
      final data = await CurriculumProgressApi(widget.ownerUid).get();
      if (!mounted || version != _version) return;
      setState(() {
        _data = data;
        _loading = false;
        _expanded.removeWhere((id) => !data.semesters.any((s) => s.id == id));
        if (!_initialized && data.semesters.isNotEmpty) {
          _expanded.add(data.semesters.first.id);
          _initialized = true;
        }
      });
    } catch (_) {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  String stateName(String state) => switch (state) {
    'passed' => tr('✓ Đã đạt', '✓ Passed'),
    'failed' => tr('✕ Chưa đạt', '✕ Failed'),
    'in_progress' => tr('Đang học', 'In progress'),
    'registered' => tr('Đã đăng ký', 'Registered'),
    'blocked' => tr('Thiếu tiên quyết', 'Prerequisite unmet'),
    _ => tr('Chưa có kết quả', 'No result yet'),
  };
  Widget _badge(String state) => Container(
    constraints: const BoxConstraints(maxWidth: 104),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: switch (state) {
        'passed' => AppTheme.pale,
        'in_progress' => AppTheme.navy,
        'registered' => const Color(0xFFFFF1D6),
        'blocked' => _gray,
        _ => Colors.white,
      },
      borderRadius: BorderRadius.circular(12),
      border: state == 'failed'
          ? Border.all(color: _red)
          : state == 'not_started'
          ? Border.all(color: _gray)
          : null,
    ),
    child: Text(
      stateName(state),
      textAlign: TextAlign.center,
      style: AppTheme.text(
        11,
        color: state == 'in_progress'
            ? Colors.white
            : state == 'failed'
            ? _red
            : AppTheme.navy,
        weight: FontWeight.w700,
      ),
    ),
  );
  Widget _counter(String label, int value, {Color color = AppTheme.navy}) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _soft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTheme.text(
                  11,
                  color: AppTheme.muted,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$value ${tr('TC', 'cr')}',
                style: AppTheme.text(15, color: color, weight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
  Widget _summary(CurriculumProgress data) => profileCard([
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Tín chỉ tích lũy', 'Earned credits'),
                  style: AppTheme.text(
                    13,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${data.completedCredits} / ${data.requiredCredits > 0 ? data.requiredCredits : '—'} ${tr('TC', 'cr')}',
                style: AppTheme.text(
                  13,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: data.requiredCredits > 0
                  ? (data.completedCredits / data.requiredCredits)
                        .clamp(0, 1)
                        .toDouble()
                  : 0,
              color: AppTheme.yellow,
              backgroundColor: AppTheme.pale,
            ),
          ),
          if (data.curriculumName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              translated(data.curriculumName, data.curriculumNameEn),
              style: AppTheme.text(10, color: AppTheme.muted),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              _counter(tr('Đã đạt', 'Earned'), data.completedCredits),
              const SizedBox(width: 8),
              _counter(
                tr('Còn thiếu', 'Remaining'),
                data.remainingCredits,
                color: _red,
              ),
            ],
          ),
        ],
      ),
    ),
  ]);
  Widget _chevron(bool expanded) => SizedBox(
    width: 18,
    height: 18,
    child: Center(
      child: SvgPicture.asset(
        'assets/icons/progress/${expanded ? 'chevron_down' : 'chevron_right'}.svg',
        width: expanded ? 11 : 6.5,
        height: expanded ? 6.5 : 11,
      ),
    ),
  );
  String groupName(ProgressGroup group) {
    if (group.requirementType != 'elective') return tr('Bắt buộc', 'Required');
    final name = translated(group.name, group.nameEn);
    return name.isEmpty
        ? tr('Tự chọn', 'Elective')
        : '${tr('Tự chọn', 'Elective')} · $name';
  }

  Widget _semester(ProgressSemester semester) {
    final expanded = _expanded.contains(semester.id),
        current = _data?.currentTermId == semester.id;
    return profileCard([
      Material(
        color: Colors.white,
        child: InkWell(
          onTap: () => setState(() {
            expanded
                ? _expanded.remove(semester.id)
                : _expanded.add(semester.id);
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${tr('Năm', 'Year')} ${semester.studyYear} · ${tr('HK', 'Semester')} ${semester.semester}',
                        style: AppTheme.text(
                          15,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (semester.academicYear.isNotEmpty)
                        Text(
                          semester.academicYear,
                          style: AppTheme.text(10, color: AppTheme.muted),
                        ),
                      if (current)
                        Text(
                          tr('Học kỳ hiện tại', 'Current semester'),
                          style: AppTheme.text(
                            10,
                            color: AppTheme.muted,
                            weight: FontWeight.w600,
                          ),
                        ),
                      if (semester.failedCount > 0)
                        Text(
                          '${semester.failedCount} ${tr('môn chưa đạt', 'failed course(s)')}',
                          style: AppTheme.text(
                            10,
                            color: _red,
                            weight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${semester.completedCredits} / ${semester.requiredCredits} ${tr('TC', 'cr')}',
                  style: AppTheme.text(
                    12,
                    color: AppTheme.muted,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                _chevron(expanded),
              ],
            ),
          ),
        ),
      ),
      if (expanded)
        for (final group in semester.groups) ...[
          Container(
            width: double.infinity,
            color: _soft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              groupName(group),
              style: AppTheme.text(
                12,
                color: AppTheme.muted,
                weight: FontWeight.w700,
              ),
            ),
          ),
          for (final course in group.courses) _course(course),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${tr('Cộng học phần', 'Total')} ${groupName(group)}: ${group.requiredCredits} ${tr('TC', 'cr')}',
                textAlign: TextAlign.right,
                style: AppTheme.text(
                  12,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
    ]);
  }

  Widget _course(ProgressCourse course) => Material(
    color: Colors.white,
    child: InkWell(
      onTap: () => _detail(course),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppTheme.pale)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    translated(course.name, course.nameEn),
                    style: AppTheme.text(
                      13,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${course.courseId} · ${course.credits} ${tr('TC', 'cr')}',
                    style: AppTheme.text(11, color: AppTheme.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _badge(course.status),
          ],
        ),
      ),
    ),
  );
  Widget _info(String title, String value, {bool last = false}) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: AppTheme.pale)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            title,
            style: AppTheme.text(
              12,
              color: AppTheme.muted,
              weight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.text(
              13,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _dependency(ProgressDependency dep) => Container(
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: _soft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '${dep.courseId} · ${translated(dep.name, dep.nameEn)}',
            style: AppTheme.text(
              13,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _badge(dep.passed ? 'passed' : 'not_started'),
      ],
    ),
  );
  String departmentName(ProgressCourse course) {
    if (widget.language == 'en' &&
        course.departmentEn.isEmpty &&
        course.department == 'Viện Đào tạo quốc tế')
      return 'Institute of International Education';
    return translated(course.department, course.departmentEn);
  }

  void _detail(ProgressCourse course) {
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
            maxHeight: MediaQuery.sizeOf(ctx).height * .88,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _gray,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        translated(course.name, course.nameEn),
                        style: AppTheme.text(
                          18,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _badge(course.status),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _soft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _info(tr('Mã học phần', 'Course code'), course.courseId),
                      _info(
                        tr('Tín chỉ', 'Credits'),
                        '${course.credits} ${tr('tín chỉ', 'credits')}',
                      ),
                      _info(
                        tr('Khoa/Bộ môn', 'Department'),
                        departmentName(course).isEmpty
                            ? '—'
                            : departmentName(course),
                      ),
                      _info(
                        tr('Học phần học trước', 'Prior courses'),
                        course.precedingCourses.isEmpty
                            ? tr('Chưa có thông tin', 'Not provided')
                            : course.precedingCourses
                                  .map((p) => p.courseId)
                                  .join(', '),
                        last: true,
                      ),
                    ],
                  ),
                ),
                for (final dep in course.prerequisites) _dependency(dep),
                if (course.totalScore != null ||
                    course.letterGrade != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${tr('Kết quả', 'Result')}: ${course.totalScore?.toStringAsFixed(1) ?? '—'} · ${{'P', 'Đ'}.contains(course.letterGrade) ? tr('Đ', 'P') : course.letterGrade ?? '—'}',
                    style: AppTheme.text(
                      13,
                      color: AppTheme.navy,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
                if (!course.countsTowardCredits) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      'Học phần không cộng vào tín chỉ chương trình.',
                      'This course does not count toward curriculum credits.',
                    ),
                    style: AppTheme.text(12, color: AppTheme.muted),
                  ),
                ],
                const SizedBox(height: 16),
                profileAction(tr('Quay lại', 'Back'), () => Navigator.pop(ctx)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Column(
      children: [
        ProfileHeader(
          tr('Tiến độ CTĐT', 'Curriculum progress'),
          onBack: widget.onBack,
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _failed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr(
                            'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',
                            'Something went wrong. Please try again later.',
                          ),
                          textAlign: TextAlign.center,
                          style: AppTheme.text(14, color: AppTheme.navy),
                        ),
                        TextButton(
                          onPressed: _load,
                          child: Text(tr('Thử lại', 'Retry')),
                        ),
                      ],
                    ),
                  ),
                )
              : data == null ||
                    data.curriculumId.isEmpty ||
                    data.semesters.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      tr(
                        'Chưa có thông tin chương trình đào tạo.',
                        'No curriculum information available.',
                      ),
                      textAlign: TextAlign.center,
                      style: AppTheme.text(14, color: AppTheme.muted),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      _summary(data),
                      for (final semester in data.semesters) ...[
                        const SizedBox(height: 12),
                        _semester(semester),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
