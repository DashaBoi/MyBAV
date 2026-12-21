import 'package:mybav/core/localization/app_language.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';
import '../models/calendar_models.dart';

class CalendarFilterSheet extends StatefulWidget {
  const CalendarFilterSheet({
    super.key,
    required this.options,
    required this.selection,
  });
  final CalendarOptions options;
  final CalendarSelection selection;
  @override
  State<CalendarFilterSheet> createState() => _CalendarFilterSheetState();
}

class _CalendarFilterSheetState extends State<CalendarFilterSheet> {
  late CalendarSelection _selection;
  late String _year;
  late int _semester;
  int _emptyRound = 1;
  CalendarTerm? get _term =>
      _selection.isEmptyTerm ? null : widget.options.term(_selection);
  CalendarRound? get _round =>
      _selection.isEmptyTerm ? null : widget.options.round(_selection);

  @override
  void initState() {
    super.initState();
    _selection = widget.selection;
    _year = _selection.isEmptyTerm ? _selection.emptyYear! : _term!.year;
    _semester = _selection.isEmptyTerm
        ? _selection.emptySemester!
        : _term!.semester;
  }



  void _chooseSemester(String year, int semester) {
    setState(() {
      _year = year;
      _semester = semester;
      _emptyRound = 1;
      _selection = widget.options.selectionForSemester(year, semester);
    });
  }

  Widget _label(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      value,
      style: AppTheme.text(12, color: AppTheme.muted, weight: FontWeight.w600),
    ),
  );

  Widget _choice(
    String label,
    bool selected,
    VoidCallback onTap, {
    String? subtitle,
  }) => Material(
    color: selected ? AppTheme.navy : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected || subtitle == null ? AppTheme.navy : AppTheme.pale,
      ),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        alignment: subtitle == null ? Alignment.center : Alignment.centerLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: subtitle == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTheme.text(
                13,
                color: selected ? Colors.white : AppTheme.navy,
                weight: FontWeight.w700,
                height: 1.3,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle,
                style: AppTheme.text(
                  10,
                  color: selected ? Colors.white : AppTheme.muted,
                  height: 1.3,
                ),
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final years = widget.options.terms.map((t) => t.year).toSet().toList()
      ..sort();
    // Always show all semester choices for students AND lecturers, even without timetable data.
    final semesters = [1, 2, 3];
    final term = _term;
    final round = _round;
    return FractionallySizedBox(
      heightFactor: .88,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCDCE2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppLanguage.tr('Chọn thời gian', 'Select time'),
                    style: AppTheme.text(
                      18,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Material(
                    color: AppTheme.pale,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Center(
                          child: SvgPicture.asset('assets/calendar/close.svg'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label(AppLanguage.tr('Năm học', 'Academic year')),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppTheme.navy,
                          border: Border.all(color: AppTheme.navy),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _year,
                            isExpanded: true,
                            dropdownColor: Colors.white,
                            iconEnabledColor: Colors.white,
                            style: AppTheme.text(
                              13,
                              color: AppTheme.navy,
                              weight: FontWeight.w700,
                            ),
                            selectedItemBuilder: (_) => [
                              for (final year in years)
                                Center(
                                  child: Text(
                                    year,
                                    style: AppTheme.text(
                                      13,
                                      color: Colors.white,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                            items: [
                              for (final year in years)
                                DropdownMenuItem(
                                  value: year,
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: year == _year
                                          ? AppTheme.navy
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      year,
                                      style: AppTheme.text(
                                        13,
                                        color: year == _year
                                            ? Colors.white
                                            : AppTheme.navy,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                            onChanged: (year) {
                              if (year != null)
                                _chooseSemester(year, _semester);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _label(AppLanguage.tr('Học kỳ', 'Semester')),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final semester in semesters)
                                      SizedBox(
                                        width: 70,
                                        child: _choice(
                                          semester == 3
                                              ? AppLanguage.tr('Hè', 'Summer')
                                              : AppLanguage.tr(
                                                  'HK$semester',
                                                  'S$semester',
                                                ),
                                          semester == _semester,
                                          () =>
                                              _chooseSemester(_year, semester),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _label(AppLanguage.tr('Đợt', 'Round')),
                                if (term != null)
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final value in term.rounds)
                                        SizedBox(
                                          width: 70,
                                          child: _choice(
                                            AppLanguage.tr(
                                              'Đợt ${value.number}',
                                              'Round ${value.number}',
                                            ),
                                            value.number == round?.number,
                                            () => setState(
                                              () => _selection =
                                                  CalendarSelection(
                                                    term.id,
                                                    value.number,
                                                    dateKey(
                                                      value.weeks.first.start,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  )
                                else
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final r in _semester == 3
                                          ? const [1]
                                          : const [1, 2])
                                        SizedBox(
                                          width: 70,
                                          child: _choice(
                                            AppLanguage.tr(
                                              'Đợt $r',
                                              'Round $r',
                                            ),
                                            _emptyRound == r,
                                                () => setState(
                                                  () => _emptyRound = r,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      _label(AppLanguage.tr('Tuần', 'Week')),
                      if (term == null || round == null)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            AppLanguage.tr(
                              'Chưa có lịch học trong học kỳ này.',
                              'No lessons in this semester.',
                            ),
                            style: AppTheme.text(13, color: AppTheme.muted),
                          ),
                        )
                      else
                        for (var i = 0; i < round.weeks.length; i += 2)
                          Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var j = i; j < i + 2; j++) ...[
                                  if (j > i) const SizedBox(width: 8),
                                  Expanded(
                                    child: j >= round.weeks.length
                                        ? const SizedBox()
                                        : _choice(
                                            AppLanguage.tr(
                                              'Tuần ${round.weeks[j].number}',
                                              'Week ${round.weeks[j].number}',
                                            ),
                                            dateKey(round.weeks[j].start) ==
                                                _selection.startDate,
                                            () => setState(
                                              () => _selection =
                                                  CalendarSelection(
                                                    term.id,
                                                    round.number,
                                                    dateKey(
                                                      round.weeks[j].start,
                                                    ),
                                                  ),
                                            ),
                                            subtitle:
                                                '${shortDate(round.weeks[j].start)} – ${shortDate(round.weeks[j].end)}',
                                          ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.yellow,
                    foregroundColor: AppTheme.navy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(_selection),
                  child: Text(
                    AppLanguage.tr(
                      'Xem thời gian đã chọn',
                      'View selected time',
                    ),
                    style: AppTheme.text(
                      16,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
