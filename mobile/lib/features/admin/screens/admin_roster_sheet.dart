import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'admin_ui.dart';

Future<void> showAdminRoster(
  BuildContext context,
  AdminApi api,
  AdminSection section,
  String language,
) async {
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
      child: _AdminRoster(api: api, section: section, language: language),
    ),
  );
}

class _AdminRoster extends StatefulWidget {
  final AdminApi api;
  final AdminSection section;
  final String language;
  const _AdminRoster({
    required this.api,
    required this.section,
    required this.language,
  });
  @override
  State<_AdminRoster> createState() => _AdminRosterState();
}

class _AdminRosterState extends State<_AdminRoster> {
  final _search = TextEditingController();
  AdminRoster? _roster;
  bool _loading = true;
  Object? _error;
  String tr(String vi, String en) => profileText(widget.language, vi, en);
  @override
  void initState() {
    super.initState();
    _search.addListener(_changed);
    _load();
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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.api.roster(widget.section.id);
      if (mounted) setState(() => _roster = result);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = adminSearchKey(_search.text.trim());
    final students =
        _roster?.students
            .where(
              (s) => adminSearchKey(
                '${s.code} ${s.name} ${s.cohort}',
              ).contains(query),
            )
            .toList() ??
        <AdminStudent>[];
    return SafeArea(
      top: false,
      child: Column(
        children: [
          adminHeader(
            tr('Danh sách sinh viên', 'Student roster'),
            onBack: () => Navigator.pop(context),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.section.code,
                  style: AppTheme.text(
                    16,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.section.name(widget.language),
                  style: AppTheme.text(13, color: AppTheme.muted),
                ),
                const SizedBox(height: 12),
                adminSearch(
                  _search,
                  tr(
                    'Tìm tên, mã sinh viên hoặc lớp',
                    'Search name, student ID or cohort',
                  ),
                ),
                if (_roster != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${tr('Hiển thị', 'Showing')} ${students.length}/${_roster!.students.length} · ${tr('Sĩ số tối đa', 'Capacity')}: ${_roster!.capacity}',
                      style: AppTheme.text(12, color: AppTheme.muted),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? adminFailure(_error!, widget.language, _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: [
                        if (students.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              tr(
                                'Không có sinh viên phù hợp.',
                                'No matching students.',
                              ),
                              style: AppTheme.text(14, color: AppTheme.muted),
                            ),
                          ),
                        for (final s in students)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: profileCard([
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s.name,
                                            style: AppTheme.text(
                                              14,
                                              color: AppTheme.navy,
                                              weight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            s.code,
                                            style: AppTheme.text(
                                              12,
                                              color: AppTheme.muted,
                                            ),
                                          ),
                                          Text(
                                            s.cohort,
                                            style: AppTheme.text(
                                              12,
                                              color: AppTheme.muted,
                                            ),
                                          ),
                                          if (!s.active)
                                            Text(
                                              tr(
                                                'Tài khoản không hoạt động',
                                                'Inactive account',
                                              ),
                                              style: AppTheme.text(
                                                11,
                                                color: AppTheme.error,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        adminStatus(s.status, widget.language),
                                        textAlign: TextAlign.right,
                                        style: AppTheme.text(
                                          11,
                                          color: AppTheme.navy,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ]),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
