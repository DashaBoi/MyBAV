import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../models/registration_models.dart';

String _tr(String language, String vi, String en) =>
    profileText(language, vi, en);
TextStyle _text(
  double size, {
  bool bold = false,
  Color color = AppTheme.navy,
}) => AppTheme.text(
  size,
  color: color,
  weight: bold ? FontWeight.w700 : FontWeight.w500,
);
Widget _bottom(List<Widget> children) => Container(
  padding: const EdgeInsets.all(16),
  decoration: const BoxDecoration(
    color: Colors.white,
    border: Border(top: BorderSide(color: AppTheme.pale)),
  ),
  child: SafeArea(
    top: false,
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
  ),
);
Widget _navyAction(String label, VoidCallback onTap) => SizedBox(
  width: double.infinity,
  height: 48,
  child: FilledButton(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      backgroundColor: AppTheme.navy,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Text(label, style: _text(16, bold: true, color: Colors.white)),
  ),
);
Widget _course(
  RegistrationSection s,
  String language, {
  String? schedule,
  String? rounds,
}) {
  final en = language == 'en';
  final slots = s.lessons
      .map((l) {
        final d = DateTime.tryParse(l.date);
        if (d == null) return '';
        final day = en
            ? const [
                'Mon',
                'Tue',
                'Wed',
                'Thu',
                'Fri',
                'Sat',
                'Sun',
              ][d.weekday - 1]
            : d.weekday == 7
            ? 'CN'
            : 'Thứ ${d.weekday + 1}';
        return '$day · ${en ? 'Period' : 'Ca'} ${l.shift}';
      })
      .where((s) => s.isNotEmpty)
      .toSet()
      .join(' - ');
  return profileCard([
    Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Text(
              '${s.courseCode} · ${en && s.courseNameEn.isNotEmpty ? s.courseNameEn : s.courseName}',
              style: _text(15, bold: true),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${s.sectionCode} · ${rounds ?? '${en ? 'Round' : 'Đợt'} ${s.rounds.join(', ')}'}',
            style: _text(13, bold: true),
          ),
          const SizedBox(height: 3),
          Text(schedule ?? slots, style: _text(12, color: AppTheme.muted)),
        ],
      ),
    ),
  ]);
}

class RegistrationAllocationView extends StatelessWidget {
  final RegistrationPageData data;
  final String language;
  final VoidCallback onBack, onSupplemental, onPreview;
  const RegistrationAllocationView({
    super.key,
    required this.data,
    required this.language,
    required this.onBack,
    required this.onSupplemental,
    required this.onPreview,
  });
  String tr(String vi, String en) => _tr(language, vi, en);
  @override
  Widget build(BuildContext context) {
    final entries =
        <({RegistrationAllocation result, RegistrationSection section})>[];
    for (final r in data.allocationResults) {
      final sections = data.sections.where((s) => s.id == r.sectionId);
      if (sections.isNotEmpty)
        entries.add((result: r, section: sections.first));
    }
    final needsAnother = entries.any((e) => e.result.outcome != 'won');
    return ColoredBox(
      color: profileBackground,
      child: Column(
        children: [
          ProfileHeader(
            tr('Kết quả xếp lớp', 'Class allocation results'),
            onBack: onBack,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final entry in entries) ...[
                  Builder(
                    builder: (_) {
                      final r = entry.result;
                      final won = r.outcome == 'won';
                      final subtitle = won
                          ? (r.lottery
                                ? tr('Trúng bốc thăm', 'Selected in the draw')
                                : tr('Lớp còn đủ chỗ', 'Places available'))
                          : tr(
                              'Mời bạn đăng ký bổ sung vào lớp khác còn chỗ của cùng học phần.',
                              'Choose another available class for this course during supplemental registration.',
                            );
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: won ? AppTheme.navy : const Color(0xFFFFF1D6),
                          borderRadius: BorderRadius.circular(16),
                          border: won
                              ? null
                              : Border.all(color: AppTheme.yellow, width: 1.8),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTheme.yellow,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: SvgPicture.asset(
                                'assets/icons/registration/${won ? 'allocation_check' : 'allocation_warning'}.svg',
                                width: 24,
                                height: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    won
                                        ? tr(
                                            'Bạn đã được xếp chính thức vào lớp',
                                            'You have an official place in this class',
                                          )
                                        : tr(
                                            'Bạn chưa được xếp lớp',
                                            'You have not been allocated a place',
                                          ),
                                    style: _text(
                                      16,
                                      bold: true,
                                      color: won ? Colors.white : AppTheme.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    subtitle,
                                    style: _text(
                                      12,
                                      color: won
                                          ? AppTheme.pale
                                          : AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _course(entry.section, language),
                  if (entry.result.outcome != 'won')
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
                      child: Text(
                        switch (entry.result.outcome) {
                          'lost' =>
                            entry.result.lottery
                                ? tr(
                                    'Nguyên nhân: Không trúng bốc thăm',
                                    'Reason: Not selected in the draw',
                                  )
                                : tr(
                                    'Nguyên nhân: Lớp không còn chỗ',
                                    'Reason: No places available',
                                  ),
                          'cancelled' => tr(
                            'Nguyên nhân: Lớp bị hủy. Vui lòng chọn lớp khác của cùng học phần.',
                            'Reason: Class cancelled. Choose another class for this course.',
                          ),
                          'expired' => tr(
                            'Nguyên nhân: Quá hạn phản hồi học tiếp',
                            'Reason: No response before the deadline',
                          ),
                          _ => tr(
                            'Bạn đã chọn không học tiếp lớp này.',
                            'You chose not to continue this class.',
                          ),
                        },
                        style: _text(
                          14,
                          bold: true,
                          color: const Color(0xFFB3261E),
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ),
          _bottom([
            if (needsAnother) ...[
              profileAction(
                tr('Đăng ký bổ sung', 'Supplemental registration'),
                onSupplemental,
              ),
              const SizedBox(height: 8),
              profileAction(
                tr('Xem TKB', 'View timetable'),
                onPreview,
                outlined: true,
              ),
            ] else
              _navyAction(tr('Xem TKB', 'View timetable'), onPreview),
          ]),
        ],
      ),
    );
  }
}

class RegistrationResponseSaved extends StatelessWidget {
  final String language;
  final VoidCallback onBack;
  final bool busy;
  const RegistrationResponseSaved({
    super.key,
    required this.language,
    required this.onBack,
    this.busy = false,
  });
  @override
  Widget build(BuildContext context) {
    String tr(String vi, String en) => _tr(language, vi, en);
    return ColoredBox(
      color: profileBackground,
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.navy,
                        borderRadius: BorderRadius.circular(48),
                      ),
                      child: SvgPicture.asset(
                        'assets/icons/registration/response_check.svg',
                        width: 47.9972,
                        height: 47.9972,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      tr(
                        'Đã nhận được phản hồi của bạn',
                        'Your response has been received',
                      ),
                      textAlign: TextAlign.center,
                      style: _text(22, bold: true),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr(
                        'Kết quả xếp lớp sẽ được thông báo sau khi kết thúc 3 ngày phản hồi. Lớp vượt sĩ số sẽ được bốc thăm trong số sinh viên chọn học tiếp.',
                        'Results will be announced after the three-day feedback period. Oversubscribed classes use a random draw among students who chose to continue.',
                      ),
                      textAlign: TextAlign.center,
                      style: _text(14, color: AppTheme.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _bottom([
            profileAction(
              tr('Về đăng ký học phần', 'Back to course registration'),
              busy ? null : onBack,
            ),
          ]),
        ],
      ),
    );
  }
}

class RegistrationStopReason extends StatefulWidget {
  final RegistrationSection section;
  final String language, schedule, rounds;
  final bool busy;
  final VoidCallback onBack;
  final void Function(String, String) onSubmit;
  const RegistrationStopReason({
    super.key,
    required this.section,
    required this.language,
    required this.schedule,
    required this.rounds,
    required this.busy,
    required this.onBack,
    required this.onSubmit,
  });
  @override
  State<RegistrationStopReason> createState() => _RegistrationStopReasonState();
}

class _RegistrationStopReasonState extends State<RegistrationStopReason> {
  String? reason;
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String tr(String vi, String en) => _tr(widget.language, vi, en);
    return ColoredBox(
      color: profileBackground,
      child: Column(
        children: [
          ProfileHeader(
            tr('Lý do không chọn lớp', 'Reason for not continuing'),
            onBack: widget.busy ? null : widget.onBack,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _course(
                  widget.section,
                  widget.language,
                  schedule: widget.schedule,
                  rounds: widget.rounds,
                ),
                const SizedBox(height: 16),
                Text(
                  tr(
                    'Vì sao bạn không chọn lớp này?',
                    'Why are you not continuing this class?',
                  ),
                  style: _text(14, bold: true),
                ),
                const SizedBox(height: 12),
                profileCard([
                  for (final item in <(String, String)>[
                    (
                      'not_suitable',
                      tr(
                        'Vì môn học không phù hợp',
                        'The course is not suitable',
                      ),
                    ),
                    (
                      'schedule_conflict',
                      tr('Bị trùng lịch', 'Schedule conflict'),
                    ),
                    ('other', tr('Ý kiến khác', 'Other')),
                  ]) ...[
                    ListTile(
                      title: Text(item.$2, style: _text(14)),
                      trailing: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: reason == item.$1
                                ? AppTheme.navy
                                : const Color(0xFFDCDCE2),
                            width: 2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: reason == item.$1
                            ? Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: AppTheme.yellow,
                                  shape: BoxShape.circle,
                                ),
                              )
                            : null,
                      ),
                      onTap: widget.busy
                          ? null
                          : () => setState(() => reason = item.$1),
                    ),
                    if (item.$1 != 'other')
                      const Divider(height: 1, color: AppTheme.pale),
                  ],
                  if (reason == 'other')
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: TextField(
                        controller: controller,
                        maxLength: 1000,
                        maxLines: 3,
                        enabled: !widget.busy,
                        onChanged: (_) => setState(() {}),
                        style: _text(14),
                        decoration: InputDecoration(
                          hintText: tr(
                            'Nhập lý do của bạn',
                            'Enter your reason',
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppTheme.yellow,
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              ],
            ),
          ),
          _bottom([
            profileAction(
              tr('Nộp', 'Submit'),
              widget.busy ||
                      reason == null ||
                      (reason == 'other' && controller.text.trim().isEmpty)
                  ? null
                  : () => widget.onSubmit(reason!, controller.text.trim()),
            ),
          ]),
        ],
      ),
    );
  }
}
