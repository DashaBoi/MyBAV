import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'admin_ui.dart';
import 'admin_roster_sheet.dart';
import 'admin_schedule_sheet.dart';

/// Preserve the current semester when the selected year has it; otherwise use
/// the first available semester. IDs and available choices come from the API.
AdminTerm? adminTermForYear(List<AdminTerm> terms, String year, int? semester) {
  final matches = terms.where((term) => term.year == year).toList()
    ..sort((a, b) => a.semester.compareTo(b.semester));
  for (final term in matches) {
    if (term.semester == semester) return term;
  }
  return matches.isEmpty ? null : matches.first;
}

class AdminClassesPage extends StatefulWidget {
  final AdminCatalog catalog;
  final AdminApi api;
  final Future<void> Function() onRefresh;
  final ValueChanged<String> onTerm;
  const AdminClassesPage({
    super.key,
    required this.catalog,
    required this.api,
    required this.onRefresh,
    required this.onTerm,
  });
  @override
  State<AdminClassesPage> createState() => _AdminClassesPageState();
}

class _AdminClassesPageState extends State<AdminClassesPage> {
  final _search = TextEditingController();
  String _lecturer = '';
  int _round = 0;
  String get language => widget.catalog.language;
  String tr(String vi, String en) => profileText(language, vi, en);
  @override
  void initState() {
    super.initState();
    _search.addListener(_changed);
  }

  void _changed() {
    setState(() {});
  }

  @override
  void dispose() {
    _search.removeListener(_changed);
    _search.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminClassesPage old) {
    super.didUpdateWidget(old);
    if (old.catalog.termId != widget.catalog.termId) {
      _lecturer = '';
      _round = 0;
    }
  }

  Widget _filterTile(
    String label,
    String value,
    List<(String, String)> options,
    ValueChanged<String> onChanged,
  ) => Container(
    height: 80,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.text(
            11,
            color: AppTheme.muted,
            weight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: options.any((option) => option.$1 == value) ? value : null,
              isExpanded: true,
              hint: Text(
                tr('Chưa có dữ liệu', 'No data'),
                style: AppTheme.text(12, color: AppTheme.muted),
              ),
              icon: const Icon(
                Icons.expand_more,
                color: AppTheme.navy,
                size: 20,
              ),
              style: AppTheme.text(
                12,
                color: AppTheme.navy,
                weight: FontWeight.w700,
              ),
              selectedItemBuilder: (context) => [
                for (final option in options)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      option.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.text(
                        12,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
              items: [
                for (final option in options)
                  DropdownMenuItem(
                    value: option.$1,
                    child: Text(
                      option.$2,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: options.isEmpty
                  ? null
                  : (selected) {
                      if (selected != null) onChanged(selected);
                    },
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _detail(AdminSection s) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: profileBackground,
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
              Text(
                tr('Chi tiết lớp', 'Class details'),
                style: AppTheme.text(
                  20,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                s.code,
                style: AppTheme.text(
                  18,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.name(language),
                style: AppTheme.text(14, color: AppTheme.navy),
              ),
              const SizedBox(height: 8),
              Text(
                '${s.lecturerName}\n${s.credits} ${tr('TC', 'credits')} · ${tr('Sĩ số', 'Enrolled')}: ${s.enrolled}/${s.capacity}\n${s.rounds.map((r) => '${tr('Đợt', 'Round')} $r').join(' · ')}\n${adminStatus(s.status, language)}',
                style: AppTheme.text(13, color: AppTheme.muted),
              ),
              const SizedBox(height: 20),
              profileAction(
                tr('Danh sách sinh viên', 'Student roster'),
                () async {
                  Navigator.pop(ctx);
                  await showAdminRoster(context, widget.api, s, language);
                },
              ),
              const SizedBox(height: 8),
              profileAction(
                tr('Xem thời khóa biểu', 'View timetable'),
                () async {
                  Navigator.pop(ctx);
                  await showAdminSchedule(
                    context,
                    api: widget.api,
                    catalog: widget.catalog,
                    sectionId: s.id,
                  );
                },
                outlined: true,
              ),
              const SizedBox(height: 8),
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

  @override
  Widget build(BuildContext context) {
    final c = widget.catalog;
    AdminTerm? currentTerm;
    for (final term in c.terms) {
      if (term.id == c.termId) {
        currentTerm = term;
        break;
      }
    }
    final years = c.terms.map((term) => term.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final selectedYear =
        currentTerm?.year ?? (years.isEmpty ? '' : years.first);
    final rawYearTerms = c.terms
        .where((term) => term.year == selectedYear)
        .toList()
      ..sort((a, b) => a.semester.compareTo(b.semester));

    final yearTermMap = <int, AdminTerm>{};
    for (final term in rawYearTerms) {
      final existing = yearTermMap[term.semester];
      if (existing == null || term.id == c.termId) {
        yearTermMap[term.semester] = term;
      }
    }
    final yearTerms = yearTermMap.values.toList()
      ..sort((a, b) => a.semester.compareTo(b.semester));
    final rounds = <int>{for (final s in c.sections) ...s.rounds}.toList()
      ..sort();
    final query = adminSearchKey(_search.text.trim());
    final items = c.sections
        .where(
          (s) =>
              (_lecturer.isEmpty || s.lecturerId == _lecturer) &&
              (_round == 0 || s.rounds.contains(_round)) &&
              adminSearchKey(
                '${s.code} ${s.courseCode} ${s.name(language)} ${s.lecturerName}',
              ).contains(query),
        )
        .toList();
    return Column(
      children: [
        adminHeader(
          tr('Lớp học phần', 'Classes'),
          actions: [
            IconButton(
              onPressed: c.termId.isEmpty
                  ? null
                  : () =>
                        showAdminSchedule(context, api: widget.api, catalog: c),
              icon: const Icon(
                Icons.calendar_month_outlined,
                color: Colors.white,
              ),
            ),
          ],
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              children: [
                adminSearch(
                  _search,
                  tr(
                    'Tìm mã lớp, môn học hoặc giảng viên',
                    'Search class, course or lecturer',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _filterTile(
                        tr('Năm học', 'Academic year'),
                        selectedYear,
                        [for (final year in years) (year, year)],
                        (year) {
                          final target = adminTermForYear(
                            c.terms,
                            year,
                            currentTerm?.semester,
                          );
                          if (target != null && target.id != c.termId)
                            widget.onTerm(target.id);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _filterTile(
                        tr('Học kỳ', 'Semester'),
                        c.termId,
                        [
                          for (final term in yearTerms)
                            (
                              term.id,
                              term.semester == 3
                                  ? tr('Hè', 'Summer')
                                  : '${tr('HK', 'Semester')} ${term.semester}',
                            ),
                        ],
                        (id) {
                          if (id != c.termId) widget.onTerm(id);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _filterTile(
                        tr('Giảng viên', 'Lecturer'),
                        _lecturer,
                        [
                          ('', tr('Tất cả', 'All')),
                          for (final teacher in c.lecturers)
                            (teacher.id, teacher.name),
                        ],
                        (id) => setState(() => _lecturer = id),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _filterTile(
                        tr('Đợt', 'Round'),
                        '$_round',
                        [
                          ('0', tr('Tất cả', 'All')),
                          for (final round in rounds)
                            ('$round', '${tr('Đợt', 'Round')} $round'),
                        ],
                        (value) => setState(() => _round = int.parse(value)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '${items.length} ${tr('lớp học phần', 'classes')}',
                  style: AppTheme.text(12, color: AppTheme.muted),
                ),
                const SizedBox(height: 10),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      tr('Không có lớp phù hợp.', 'No matching classes.'),
                      textAlign: TextAlign.center,
                      style: AppTheme.text(14, color: AppTheme.muted),
                    ),
                  ),
                for (final s in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () => _detail(s),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.code,
                                      style: AppTheme.text(
                                        15,
                                        color: AppTheme.navy,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${s.enrolled}/${s.capacity}',
                                    style: AppTheme.text(
                                      12,
                                      color: AppTheme.muted,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                s.name(language),
                                style: AppTheme.text(
                                  13,
                                  color: AppTheme.navy,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                s.lecturerName,
                                style: AppTheme.text(12, color: AppTheme.muted),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                s.rounds
                                    .map((r) => '${tr('Đợt', 'Round')} $r')
                                    .join(' · '),
                                style: AppTheme.text(11, color: AppTheme.muted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
