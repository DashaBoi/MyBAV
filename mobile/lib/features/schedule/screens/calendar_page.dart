import 'package:mybav/core/localization/app_language.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';
import 'package:mybav/features/auth/models/app_user.dart';
import '../models/calendar_models.dart';
import '../services/calendar_api.dart';
import '../widgets/calendar_filter_sheet.dart';
import '../widgets/weekly_calendar_grid.dart';

/// Body of the existing HomePage Scaffold; uses its bottom navigation.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.profile});
  final AppUser profile;
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage>
    with WidgetsBindingObserver {
  final _api = CalendarApi();
  CalendarOptions? _options;
  CalendarSelection? _selection;
  CalendarWeek? _week;
  bool _loading = true;
  String? _error;
  int _request = 0;
  Timer? _dayTimer;
  String _lastDay = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastDay = dateKey(vietnamToday());
    _reloadAll();
    _dayTimer = Timer.periodic(Duration(minutes: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
        return;
      final today = dateKey(vietnamToday());
      if (today != _lastDay) {
        _lastDay = today;
        _reloadAll();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lastDay = dateKey(vietnamToday());
      _reloadAll();
    }
  }

  @override
  void dispose() {
    _request++;
    _dayTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _reloadAll({bool selectToday = false}) async {
    if (!mounted) return;
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      _week = null;
    });
    try {
      final options = await _api.getOptions();
      if (!mounted || request != _request) return;
      if (options.terms.isEmpty) {
        setState(() {
          _options = options;
          _selection = null;
          _loading = false;
        });
        return;
      }
      final previous = _selection;
      final selection = !selectToday && previous != null
          ? options.restoreSelection(previous)
          : options.initialSelection();
      setState(() {
        _options = options;
        _selection = selection;
      });
      if (selection.isEmptyTerm) {
        setState(() {
          _week = null;
          _loading = false;
        });
        return;
      }
      final week = await _api.getWeek(selection);
      if (!mounted || request != _request) return;
      setState(() {
        _week = week;
        _loading = false;
      });
    } catch (error) {
      debugPrint('Calendar load failed: $error');
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _error = calendarErrorMessage;
        });
      }
    }
  }

  Future<void> _loadWeek(CalendarSelection selection) async {
    if (!mounted) return;
    final request = ++_request;
    setState(() {
      _selection = selection;
      _week = null;
      _loading = true;
      _error = null;
    });
    if (selection.isEmptyTerm) {
      setState(() => _loading = false);
      return;
    }
    try {
      final week = await _api.getWeek(selection);
      if (!mounted || request != _request) return;
      setState(() {
        _week = week;
        _loading = false;
      });
    } catch (error) {
      debugPrint('Calendar week failed: $error');
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _error = calendarErrorMessage;
        });
      }
    }
  }

  Future<void> _chooseTime() async {
    final options = _options;
    final selection = _selection;
    if (options == null || selection == null) return;
    final result = await showModalBottomSheet<CalendarSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: AppTheme.navy.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          CalendarFilterSheet(options: options, selection: selection),
    );
    if (result != null && mounted) await _loadWeek(result);
  }

  void _moveWeek(int delta) {
    if (_loading ||
        _options == null ||
        _selection == null ||
        _selection!.isEmptyTerm)
      return;
    final selection = _selection!;
    final weeks = _options!.round(selection).weeks;
    final index = weeks.indexWhere(
      (w) => dateKey(w.start) == selection.startDate,
    );
    final next = index + delta;
    if (next < 0 || next >= weeks.length) return;
    _loadWeek(
      CalendarSelection(
        selection.termId,
        selection.round,
        dateKey(weeks[next].start),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    final selection = _selection;
    final term = options != null && selection != null && !selection.isEmptyTerm
        ? options.term(selection)
        : null;
    String title;
    if (selection != null && selection.isEmptyTerm) {
      final semesterLabel = selection.emptySemester == 3
          ? AppLanguage.tr('Hè', 'Summer')
          : AppLanguage.tr(
              'HK${selection.emptySemester}',
              'S${selection.emptySemester}',
            );
      title = '$semesterLabel ${selection.emptyYear!.replaceAll('-', '–')}';
    } else if (term != null && selection != null) {
      title =
          '${term.semesterLabel} ${term.year.replaceAll('-', '–')} · ${AppLanguage.tr('Đợt', 'Round')} ${selection.round}';
    } else {
      title = widget.profile.role == 'lecturer'
          ? AppLanguage.tr('Lịch giảng dạy', 'Teaching schedule')
          : AppLanguage.tr('Lịch học', 'Timetable');
    }

    return ColoredBox(
      color: AppTheme.navy,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      style: AppTheme.text(
                        17,
                        weight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: selection == null ? null : _chooseTime,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppLanguage.tr('Thời gian', 'Time'),
                              style: AppTheme.text(
                                13,
                                color: AppTheme.navy,
                                weight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(width: 4),
                            SvgPicture.asset(
                              'assets/calendar/dropdown.svg',
                              width: 14,
                              height: 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ColoredBox(color: Colors.white, child: _content()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    if (_loading)
      return Center(child: CircularProgressIndicator(color: AppTheme.navy));
    if (_error != null)
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: AppTheme.text(14, color: AppTheme.muted),
              ),
              TextButton(
                onPressed: _reloadAll,
                child: Text(
                  AppLanguage.tr('Thử lại', 'Retry'),
                  style: AppTheme.text(
                    14,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    if (_options?.terms.isEmpty == true)
      return Center(
        child: Text(
          AppLanguage.tr(
            'Bạn chưa có lớp học.',
            'You do not have any classes yet.',
          ),
          style: AppTheme.text(14, color: AppTheme.muted),
        ),
      );
    if (_selection?.isEmptyTerm == true)
      return Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  AppLanguage.tr(
                    'Chưa có lịch học trong học kỳ này.',
                    'No lessons in this semester.',
                  ),
                  textAlign: TextAlign.center,
                  style: AppTheme.text(14, color: AppTheme.muted),
                ),
              ),
            ),
          ),
          TextButton(
            onPressed: () => _reloadAll(selectToday: true),
            child: Text(
              AppLanguage.tr('Hôm nay', 'Today'),
              style: AppTheme.text(
                12,
                color: AppTheme.navy,
                weight: FontWeight.w700,
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, 8),
            child: const CalendarLegend(),
          ),
        ],
      );
    final week = _week;
    final options = _options;
    final selection = _selection;
    if (week == null || options == null || selection == null)
      return const SizedBox.shrink();
    final weeks = options.round(selection).weeks;
    final index = weeks.indexWhere(
      (w) => dateKey(w.start) == selection.startDate,
    );
    return Column(
      children: [
        Expanded(
          child: WeeklyCalendarGrid(
            key: ValueKey(
              '${selection.termId}/${selection.round}/${selection.startDate}',
            ),
            week: week,
            shifts: options.shifts,
            isLecturer: widget.profile.role == 'lecturer',
            onRefresh: _reloadAll,
          ),
        ),
        SizedBox(
          height: 36,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: AppLanguage.tr('Tuần trước', 'Previous week'),
                padding: EdgeInsets.zero,
                onPressed: index > 0 ? () => _moveWeek(-1) : null,
                icon: const Icon(Icons.chevron_left, color: AppTheme.navy),
              ),
              Text(
                AppLanguage.tr('Tuần ${index + 1}', 'Week ${index + 1}'),
                style: AppTheme.text(
                  12,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _reloadAll(selectToday: true),
                child: Text(
                  AppLanguage.tr('Hôm nay', 'Today'),
                  style: AppTheme.text(
                    12,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: AppLanguage.tr('Tuần sau', 'Next week'),
                padding: EdgeInsets.zero,
                onPressed: index < weeks.length - 1 ? () => _moveWeek(1) : null,
                icon: const Icon(Icons.chevron_right, color: AppTheme.navy),
              ),
            ],
          ),
        ),
        const CalendarLegend(),
      ],
    );
  }
}
