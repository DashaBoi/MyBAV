import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../../schedule/models/calendar_models.dart';
import '../../schedule/widgets/lesson_detail_sheet.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'admin_ui.dart';

Future<void> showAdminSchedule(
  BuildContext context, {
  required AdminApi api,
  required AdminCatalog catalog,
  String sectionId = '',
  String lecturerId = '',
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: profileBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (ctx) => SizedBox(
      height: MediaQuery.sizeOf(ctx).height * .92,
      child: _AdminSchedule(
        api: api,
        catalog: catalog,
        sectionId: sectionId,
        lecturerId: lecturerId,
      ),
    ),
  );
}

class _AdminSchedule extends StatefulWidget {
  final AdminApi api;
  final AdminCatalog catalog;
  final String sectionId, lecturerId;
  const _AdminSchedule({
    required this.api,
    required this.catalog,
    required this.sectionId,
    required this.lecturerId,
  });
  @override
  State<_AdminSchedule> createState() => _AdminScheduleState();
}

class _AdminScheduleState extends State<_AdminSchedule> {
  late DateTime _start;
  late String _section, _lecturer;
  CalendarWeek? _week;
  bool _loading = true;
  Object? _error;
  int _version = 0;
  String get language => widget.catalog.language;
  String tr(String vi, String en) => profileText(language, vi, en);
  @override
  void initState() {
    super.initState();
    final today = DateTime.parse(widget.catalog.today);
    _start = today.subtract(Duration(days: today.weekday - 1));
    _section = widget.sectionId;
    _lecturer = widget.lecturerId;
    _load();
  }

  Future<void> _load() async {
    final version = ++_version;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final week = await widget.api.week(
        termId: widget.catalog.termId,
        startDate: dateKey(_start),
        sectionId: _section,
        lecturerId: _lecturer,
      );
      if (mounted && version == _version) setState(() => _week = week);
    } catch (e) {
      if (mounted && version == _version) setState(() => _error = e);
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _version++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      children: [
        adminHeader(
          tr('Thời khóa biểu', 'Timetable'),
          onBack: () => Navigator.pop(context),
        ),
        Flexible(
          fit: FlexFit.loose,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  adminSelect(
                    _section,
                    [
                      ('', tr('Tất cả lớp', 'All classes')),
                      for (final s in widget.catalog.sections) (s.id, s.code),
                    ],
                    (v) {
                      setState(() => _section = v);
                      _load();
                    },
                  ),
                  const SizedBox(height: 8),
                  adminSelect(
                    _lecturer,
                    [
                      ('', tr('Tất cả giảng viên', 'All lecturers')),
                      for (final t in widget.catalog.lecturers) (t.id, t.name),
                    ],
                    (v) {
                      setState(() => _lecturer = v);
                      _load();
                    },
                  ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          setState(
                            () => _start = _start.subtract(
                              const Duration(days: 7),
                            ),
                          );
                          _load();
                        },
                        icon: const Icon(
                          Icons.chevron_left,
                          color: AppTheme.navy,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${shortDate(_start)} – ${shortDate(_start.add(const Duration(days: 6)))}/${_start.add(const Duration(days: 6)).year}',
                          textAlign: TextAlign.center,
                          style: AppTheme.text(
                            14,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          setState(
                            () => _start = _start.add(const Duration(days: 7)),
                          );
                          _load();
                        },
                        icon: const Icon(
                          Icons.chevron_right,
                          color: AppTheme.navy,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? adminFailure(_error!, language, _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      for (final day in _week!.days) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '${day.date.weekday == 7
                                ? tr('Chủ nhật', 'Sunday')
                                : language == 'en'
                                ? const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'][day.date.weekday - 1]
                                : 'Thứ ${day.date.weekday + 1}'} · ${shortDate(day.date)}',
                            style: AppTheme.text(
                              13,
                              color: AppTheme.muted,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (day.lessons.isEmpty)
                          Text(
                            tr('Không có lịch học', 'No lessons'),
                            style: AppTheme.text(12, color: AppTheme.muted),
                          ),
                        for (final lesson in day.lessons)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () async {
                                  await showLessonDetail(
                                    context,
                                    day,
                                    lesson,
                                    isLecturer: false,
                                  );
                                  if (mounted) await _load();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppTheme.pale,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          '${tr('Ca', 'Period')} ${lesson.shift}',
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
                                              lesson.sectionCode,
                                              style: AppTheme.text(
                                                14,
                                                color: AppTheme.navy,
                                                weight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              lesson.courseName,
                                              style: AppTheme.text(
                                                12,
                                                color: AppTheme.navy,
                                              ),
                                            ),
                                            Text(
                                              '${lesson.lecturerName} · ${lesson.room}',
                                              style: AppTheme.text(
                                                11,
                                                color: AppTheme.muted,
                                              ),
                                            ),
                                            if (lesson.cancelled ||
                                                lesson.replacement)
                                              Text(
                                                lesson.cancelled
                                                    ? tr('Bị hủy', 'Cancelled')
                                                    : tr('Học bù', 'Makeup'),
                                                style: AppTheme.text(
                                                  11,
                                                  color: lesson.cancelled
                                                      ? AppTheme.error
                                                      : AppTheme.navy,
                                                  weight: FontWeight.w700,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
}
