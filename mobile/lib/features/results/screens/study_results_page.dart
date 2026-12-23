import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../models/study_results_models.dart';
import '../services/study_results_api.dart';

/// Body inside ProfilePage: uses the existing home bottom navigation.
class StudyResultsPage extends StatefulWidget {
  final String ownerUid, language;
  final VoidCallback onBack;
  const StudyResultsPage({
    super.key,
    required this.ownerUid,
    required this.language,
    required this.onBack,
  });
  @override
  State<StudyResultsPage> createState() => _StudyResultsPageState();
}

class _StudyResultsPageState extends State<StudyResultsPage> {
  StudyResults? _data;
  String? _selected;
  bool _loading = true, _failed = false;
  int _request = 0;
  String tr(String vi, String en) => profileText(widget.language, vi, en);
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant StudyResultsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerUid != widget.ownerUid) {
      _data = null;
      _selected = null;
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await StudyResultsApi(widget.ownerUid).get();
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        if (!data.terms.any((t) => t.id == _selected))
          _selected = data.defaultTermId;
        _loading = false;
      });
    } catch (_) {
      if (mounted && request == _request)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  String number(double? v, {int decimals = 2}) => v == null
      ? '—'
      : v
            .toStringAsFixed(decimals)
            .replaceAll('.', widget.language == 'en' ? '.' : ',');
  String classification(String code) => switch (code) {
    'excellent' => tr('Xuất sắc', 'Excellent'),
    'good' => tr('Giỏi', 'Good'),
    'fair' => tr('Khá', 'Fair'),
    'average' => tr('Trung bình', 'Average'),
    'weak' => tr('Yếu', 'Weak'),
    _ => '—',
  };
  String termName(StudyTerm t) =>
      '${tr('Năm', 'Year')} ${t.studyYear} · ${tr('HK', 'Semester')} ${t.semester} · ${t.academicYear}';

  Future<void> _chooseTerm() async {
    final terms = _data?.terms ?? [];
    if (terms.isEmpty) return;
    String? draft = _selected;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          top: false,
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .76,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.pale,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Chọn học kỳ', 'Choose semester'),
                          style: AppTheme.text(
                            20,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: tr('Đóng', 'Close'),
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close, color: AppTheme.navy),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      itemCount: terms.length,
                      separatorBuilder: (_, index) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final t = terms[index],
                            active = draft == terms[index].id;
                        return Material(
                          color: active ? AppTheme.navy : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppTheme.pale),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => update(() => draft = t.id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      termName(t),
                                      style: AppTheme.text(
                                        13,
                                        color: active
                                            ? Colors.white
                                            : AppTheme.navy,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (active)
                                    const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  profileAction(
                    tr('Xem học kỳ đã chọn', 'View selected semester'),
                    draft == null ? null : () => Navigator.pop(ctx, draft),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => _selected = result);
  }

  Widget _metric(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.text(
            12,
            color: AppTheme.muted,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTheme.text(
              22,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _summary(StudySummary s) => profileCard([
    Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _metric(tr('GPA tích lũy', 'Cumulative GPA'), number(s.gpa4)),
              const SizedBox(width: 8),
              _metric(
                tr('Xếp loại', 'Classification'),
                classification(s.classification),
              ),
              const SizedBox(width: 8),
              _metric(
                tr('Tín chỉ', 'Credits'),
                '${s.completedCredits} ${tr('TC', 'cr')}',
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: s.requiredCredits > 0
                  ? (s.completedCredits / s.requiredCredits)
                        .clamp(0, 1)
                        .toDouble()
                  : 0,
              color: AppTheme.yellow,
              backgroundColor: AppTheme.pale,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${tr('Tiến độ chương trình đào tạo', 'Curriculum progress')} · ${s.completedCredits} / ${s.requiredCredits > 0 ? s.requiredCredits : '—'} ${tr('TC', 'cr')}',
            style: AppTheme.text(10, color: AppTheme.muted),
          ),
          const SizedBox(height: 6),
          Text(
            '${tr('Trung bình hệ 10', 'Average on 10-point scale')}: ${number(s.gpa10)}',
            style: AppTheme.text(10, color: AppTheme.muted),
          ),
        ],
      ),
    ),
  ]);

  void _detail(StudyCourse c) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.language == 'en' ? c.nameEn : c.name,
                style: AppTheme.text(
                  18,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${c.courseId} · ${c.credits} ${tr('TC', 'cr')}',
                style: AppTheme.text(13, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              Text(
                c.status == 'pending'
                    ? tr('Chưa có điểm', 'No grade yet')
                    : '${tr('Điểm tổng kết', 'Final score')}: ${number(c.totalScore, decimals: 1)} · ${_grade(c)}',
                style: AppTheme.text(
                  14,
                  color: AppTheme.navy,
                  weight: FontWeight.w600,
                ),
              ),
              if (!c.countsTowardGpa)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    tr(
                      'Học phần không tính vào GPA.',
                      'This course is excluded from GPA.',
                    ),
                    style: AppTheme.text(12, color: AppTheme.muted),
                  ),
                ),
              const SizedBox(height: 12),
              if (c.componentScores.isEmpty)
                Text(
                  tr(
                    'Chưa có dữ liệu điểm thành phần.',
                    'Component scores are not available.',
                  ),
                  style: AppTheme.text(12, color: AppTheme.muted),
                ),
              for (final part in c.componentScores)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${widget.language == 'en' ? part['nameEn'] ?? part['name'] : part['name']}'
                              '${part['weight'] != null ? ' (${((part['weight'] as num) * 100).round()}%)' : ''}',
                          style: AppTheme.text(12, color: AppTheme.navy),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        number(
                          (part['score'] as num?)?.toDouble(),
                          decimals: 1,
                        ),
                        style: AppTheme.text(
                          13,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              profileAction(
                tr('Đóng', 'Close'),
                () => Navigator.pop(ctx),
                outlined: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _grade(StudyCourse c) =>
      {'P', 'Đ'}.contains(c.letterGrade) ? tr('Đ', 'P') : c.letterGrade ?? '—';
  Widget _course(StudyCourse c, bool last) => Material(
    color: Colors.white,
    child: InkWell(
      onTap: () => _detail(c),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: AppTheme.pale)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.language == 'en' ? c.nameEn : c.name,
                    style: AppTheme.text(
                      14,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c.credits} ${tr('TC', 'cr')} · ${c.courseId}',
                    style: AppTheme.text(
                      12,
                      color: AppTheme.muted,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (c.status != 'pending') ...[
              Text(
                c.totalScore == null ? '' : number(c.totalScore, decimals: 1),
                style: AppTheme.text(
                  16,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Container(
              constraints: const BoxConstraints(minWidth: 36),
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    c.status == 'failed' ||
                        {'C', 'C+', 'D', 'D+'}.contains(c.letterGrade)
                    ? const Color(0xFFFFF1D6)
                    : AppTheme.pale,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                c.status == 'pending' ? '—' : _grade(c),
                style: AppTheme.text(
                  12,
                  color: AppTheme.navy,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final matches =
        data?.terms.where((t) => t.id == _selected).toList() ?? <StudyTerm>[];
    final term = matches.isEmpty ? null : matches.first;
    final courses =
        data?.courses.where((c) => c.termId == _selected).toList() ??
        <StudyCourse>[];
    return Column(
      children: [
        Container(
          height: 72,
          color: AppTheme.navy,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: tr('Quay lại', 'Back'),
                onPressed: widget.onBack,
                icon: SizedBox(
                  width: 24,
                  height: 24,
                  child: SvgPicture.asset('assets/icons/results/back.svg'),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  tr('Kết quả học tập', 'Academic results'),
                  style: AppTheme.text(18, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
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
              : data == null || data.terms.isEmpty
              ? Center(
                  child: Text(
                    tr(
                      'Chưa có dữ liệu kết quả học tập.',
                      'No academic results available.',
                    ),
                    style: AppTheme.text(14, color: AppTheme.muted),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 19, 16, 28),
                    children: [
                      _summary(data.summary),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _chooseTerm,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        term == null
                                            ? tr(
                                                'Chọn học kỳ',
                                                'Choose semester',
                                              )
                                            : termName(term),
                                        style: AppTheme.text(
                                          12,
                                          color: AppTheme.muted,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.keyboard_arrow_down,
                                      size: 18,
                                      color: AppTheme.navy,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${tr('GPA kỳ', 'Term GPA')}: ${number(term?.gpa4)}',
                            style: AppTheme.text(
                              12,
                              color: AppTheme.muted,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      if (courses.isEmpty)
                        Text(
                          tr(
                            'Chưa có học phần trong học kỳ này.',
                            'No courses in this semester.',
                          ),
                          style: AppTheme.text(13, color: AppTheme.muted),
                        )
                      else
                        profileCard([
                          for (int i = 0; i < courses.length; i++)
                            _course(courses[i], i == courses.length - 1),
                        ]),
                      const SizedBox(height: 12),
                      if (data.summary.sample)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
