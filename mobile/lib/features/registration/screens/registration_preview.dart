import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../models/registration_models.dart';

typedef RegistrationWeeklySlot = ({
  RegistrationSection section,
  int weekday,
  int shift,
});

/// One row per registered class + weekday + period across its recorded lessons.
/// This is a weekly summary; registration conflict checks still use actual dates on the server.
List<RegistrationWeeklySlot> summarizeRegistrationWeek(
  List<RegistrationSection> sections, {
  int round = 1,
}) {
  final seen = <(String, int, int)>{};
  final slots = <RegistrationWeeklySlot>[];
  for (final section in sections.where(
    (s) => s.holds && s.rounds.contains(round),
  )) {
    for (final lesson in section.lessons) {
      final date = DateTime.tryParse(lesson.date);
      if (date == null || lesson.shift < 1 || lesson.shift > 4) continue;
      if (seen.add((section.id, date.weekday, lesson.shift))) {
        slots.add((
          section: section,
          weekday: date.weekday,
          shift: lesson.shift,
        ));
      }
    }
  }
  slots.sort((a, b) {
    final day = a.weekday.compareTo(b.weekday);
    if (day != 0) return day;
    final shift = a.shift.compareTo(b.shift);
    return shift != 0
        ? shift
        : a.section.sectionCode.compareTo(b.section.sectionCode);
  });
  return slots;
}

Future<void> showRegistrationPreview(
  BuildContext context,
  RegistrationPageData data,
  String language,
) async {
  String tr(String vi, String en) => profileText(language, vi, en);
  String dayName(int weekday) => language == 'en'
      ? const [
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
          'Sunday',
        ][weekday - 1]
      : weekday == 7
      ? 'Chủ nhật'
      : 'Thứ ${weekday + 1}';
  var selectedRound = 1;
  final rounds = <int>{
    1,
    2,
    for (final section in data.sections) ...section.rounds.where((r) => r > 0),
  }.toList()..sort();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: profileBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final slots = summarizeRegistrationWeek(
          data.sections,
          round: selectedRound,
        );
        return SafeArea(
          top: false,
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .84,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('TKB dự kiến', 'Provisional schedule'),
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
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final round in rounds)
                          ChoiceChip(
                            label: Text('${tr('Đợt', 'Round')} $round'),
                            selected: selectedRound == round,
                            onSelected: (_) => setSheetState(() {
                              selectedRound = round;
                            }),
                            selectedColor: AppTheme.yellow,
                            backgroundColor: Colors.white,
                            labelStyle: AppTheme.text(
                              12,
                              color: AppTheme.navy,
                              weight: FontWeight.w700,
                            ),
                            side: const BorderSide(color: AppTheme.navy),
                            shape: const StadiumBorder(),
                            showCheckmark: false,
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: slots.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              tr(
                                'Chưa có lịch học của các lớp đã đăng ký trong Đợt $selectedRound.',
                                'No schedule available for your registered classes in Round $selectedRound.',
                              ),
                              textAlign: TextAlign.center,
                              style: AppTheme.text(14, color: AppTheme.muted),
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            for (int weekday = 1; weekday <= 7; weekday++)
                              if (slots.any((s) => s.weekday == weekday)) ...[
                                Text(
                                  dayName(weekday),
                                  style: AppTheme.text(
                                    12,
                                    color: AppTheme.muted,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                for (final entry in slots.where(
                                  (s) => s.weekday == weekday,
                                ))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: profileCard([
                                      Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Row(
                                          children: [
                                            Container(
                                              constraints: const BoxConstraints(
                                                minWidth: 48,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 12,
                                                  ),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: AppTheme.pale,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '${tr('Ca', 'Period')} ${entry.shift}',
                                                textAlign: TextAlign.center,
                                                style: AppTheme.text(
                                                  12,
                                                  color: AppTheme.navy,
                                                  weight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    language == 'en' &&
                                                            entry
                                                                .section
                                                                .courseNameEn
                                                                .isNotEmpty
                                                        ? entry
                                                              .section
                                                              .courseNameEn
                                                        : entry
                                                              .section
                                                              .courseName,
                                                    style: AppTheme.text(
                                                      13,
                                                      color: AppTheme.navy,
                                                      weight: FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    entry.section.sectionCode,
                                                    style: AppTheme.text(
                                                      11,
                                                      color: AppTheme.muted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ]),
                                  ),
                                const SizedBox(height: 8),
                              ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
