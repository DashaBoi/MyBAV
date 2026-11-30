import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';
import '../models/calendar_models.dart';

class CalendarFilterSheet extends StatefulWidget {
  const CalendarFilterSheet({super.key, required this.options, required this.selection});
  final CalendarOptions options;
  final CalendarSelection selection;
  @override
  State<CalendarFilterSheet> createState() => _CalendarFilterSheetState();
}

class _CalendarFilterSheetState extends State<CalendarFilterSheet> {
  late CalendarSelection _selection;
  CalendarTerm get _term => widget.options.term(_selection);
  CalendarRound get _round => widget.options.round(_selection);
  @override
  void initState() { super.initState(); _selection = widget.selection; }

  void _setTerm(CalendarTerm term) {
    final round = term.rounds.first;
    setState(() => _selection = CalendarSelection(
      term.id, round.number, dateKey(round.weeks.first.start),
    ));
  }

  Widget _label(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(value, style: AppTheme.text(12,
      color: AppTheme.muted, weight: FontWeight.w600)),
  );

  Widget _choice(String label, bool selected, VoidCallback onTap,
      {String? subtitle}) => Material(
    color: selected ? AppTheme.yellow : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: selected ? AppTheme.yellow :
          subtitle == null ? AppTheme.navy : AppTheme.pale),
    ),
    child: InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        alignment: subtitle == null ? Alignment.center : Alignment.centerLeft,
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: subtitle == null
              ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTheme.text(13, color: AppTheme.navy,
              weight: FontWeight.w700, height: 1.3)),
            if (subtitle != null) Text(subtitle,
              style: AppTheme.text(10, color: AppTheme.muted, height: 1.3)),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final years = widget.options.terms.map((t) => t.year).toSet().toList()..sort();
    final terms = widget.options.terms.where((t) => t.year == _term.year).toList();
    return FractionallySizedBox(
      heightFactor: .88,
      child: SafeArea(top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(
              color: const Color(0xFFDCDCE2), borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Chọn thời gian', style: AppTheme.text(18,
                color: AppTheme.navy, weight: FontWeight.w700)),
              Material(color: AppTheme.pale, shape: const CircleBorder(),
                child: InkWell(customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pop(),
                  child: SizedBox(width: 36, height: 36,
                    child: Center(child: SvgPicture.asset('assets/calendar/close.svg'))))),
            ]),
            const SizedBox(height: 12),
            Expanded(child: SingleChildScrollView(child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _label('Năm học'),
                Container(padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(border: Border.all(color: AppTheme.navy),
                    borderRadius: BorderRadius.circular(12)),
                  child: DropdownButtonHideUnderline(child: DropdownButton<String>(
                    value: _term.year, isExpanded: true,
                    dropdownColor: Colors.white,
                    style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w700),
                    items: [for (final year in years) DropdownMenuItem(
                      value: year, child: Center(child: Text(year)))],
                    onChanged: (year) {
                      if (year != null) _setTerm(widget.options.terms.firstWhere((t) => t.year == year));
                    },
                  )),
                ),
                const SizedBox(height: 12),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Học kỳ'),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final term in terms) SizedBox(width: 70,
                        child: _choice(term.semesterLabel, term.id == _term.id,
                          () => _setTerm(term))),
                    ]),
                  ])),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _label('Đợt'),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final round in _term.rounds) SizedBox(width: 70,
                        child: _choice('Đợt ${round.number}', round.number == _round.number, () {
                          setState(() => _selection = CalendarSelection(
                            _term.id, round.number, dateKey(round.weeks.first.start)));
                        })),
                    ]),
                  ])),
                ]),
                const SizedBox(height: 12),
                _label('Tuần'),
                for (var i = 0; i < _round.weeks.length; i += 2)
                  Padding(padding: const EdgeInsets.only(bottom: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (var j = i; j < i + 2; j++) ...[
                        if (j > i) const SizedBox(width: 8),
                        Expanded(child: j >= _round.weeks.length ? const SizedBox() :
                          _choice('Tuần ${_round.weeks[j].number}',
                            dateKey(_round.weeks[j].start) == _selection.startDate,
                            () => setState(() => _selection = CalendarSelection(
                              _term.id, _round.number, dateKey(_round.weeks[j].start))),
                            subtitle: '${shortDate(_round.weeks[j].start)} – ${shortDate(_round.weeks[j].end)}')),
                      ],
                    ])),
              ],
            ))),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppTheme.yellow,
                  foregroundColor: AppTheme.navy,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => Navigator.of(context).pop(_selection),
                child: Text('Xem thời gian đã chọn', style: AppTheme.text(16,
                  color: AppTheme.navy, weight: FontWeight.w700)),
              )),
          ]),
        ),
      ),
    );
  }
}
