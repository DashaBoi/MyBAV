import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../models/lecturer_models.dart';
import '../services/lecturer_api.dart';
import '../services/lecturer_search.dart';
import 'lecturer_detail_page.dart';
import 'lecturer_ui.dart';

class LecturersPage extends StatefulWidget {
  final String ownerUid, language;
  final VoidCallback onBack;
  final ValueChanged<VoidCallback?>? onBackHandlerChanged;
  const LecturersPage({
    super.key,
    required this.ownerUid,
    required this.language,
    required this.onBack,
    this.onBackHandlerChanged,
  });
  @override
  State<LecturersPage> createState() => _LecturersPageState();
}

class _LecturersPageState extends State<LecturersPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  List<LecturerCard> _lecturers = [];
  bool _loading = true, _failed = false;
  String? _selected;
  int _version = 0;
  String tr(String vi, String en) => lecturerText(widget.language, vi, en);
  @override
  void initState() {
    super.initState();
    _search.addListener(_queryChanged);
    widget.onBackHandlerChanged?.call(_back);
    _load();
  }

  @override
  void dispose() {
    widget.onBackHandlerChanged?.call(null);
    _search.removeListener(_queryChanged);
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LecturersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerUid != widget.ownerUid) {
      _selected = null;
      _lecturers = [];
      _search.clear();
      _load();
    }
  }

  void _queryChanged() {
    if (mounted) setState(() {});
  }

  void _back() {
    if (_selected != null) {
      setState(() => _selected = null);
    } else {
      widget.onBack();
    }
  }

  Future<void> _load() async {
    final version = ++_version;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final lecturers = await LecturerApi(widget.ownerUid).list();
      if (mounted && version == _version)
        setState(() {
          _lecturers = lecturers;
          _loading = false;
        });
    } catch (_) {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  void _open(LecturerCard lecturer) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selected = lecturer.uid);
  }

  Widget _card(LecturerCard lecturer) => Material(
    color: Colors.white,
    elevation: 2,
    shadowColor: AppTheme.navy.withValues(alpha: .1),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => _open(lecturer),
      child: Container(
        constraints: const BoxConstraints(minHeight: 234),
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LecturerPortrait(
              lecturer: lecturer,
              width: double.infinity,
              height: 134,
            ),
            const SizedBox(height: 10),
            Text(
              lecturer.fullName,
              textAlign: TextAlign.center,
              style: AppTheme.text(
                13,
                color: AppTheme.navy,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              lecturerPosition(widget.language, lecturer).isEmpty
                  ? tr('Giảng viên', 'Lecturer')
                  : lecturerPosition(widget.language, lecturer),
              textAlign: TextAlign.center,
              style: AppTheme.text(11, color: AppTheme.muted),
            ),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (_selected != null)
      return LecturerDetailPage(
        key: ValueKey('${widget.ownerUid}:$_selected'),
        ownerUid: widget.ownerUid,
        lecturerUid: _selected!,
        language: widget.language,
        onBack: _back,
      );
    final filtered = _lecturers
        .where(
          (p) => lecturerMatches(_search.text, [
            p.fullName,
            p.department,
            p.departmentEn,
            p.position,
            p.positionEn,
          ]),
        )
        .toList();
    return Column(
      children: [
        ProfileHeader(tr('Đội ngũ giảng viên', 'Lecturers'), onBack: _back),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: TextField(
            controller: _search,
            autocorrect: false,
            enableSuggestions: false,
            style: AppTheme.text(14, color: AppTheme.navy),
            decoration: InputDecoration(
              hintText: tr('Tìm giảng viên', 'Search lecturers'),
              hintStyle: AppTheme.text(14, color: AppTheme.muted),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFDCDCE2)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFDCDCE2)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.navy),
              ),
              suffixIcon: _search.text.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(11),
                      child: lecturerIcon('search', size: 22),
                    )
                  : IconButton(
                      tooltip: tr('Xóa tìm kiếm', 'Clear search'),
                      onPressed: _search.clear,
                      icon: const Icon(
                        Icons.close,
                        color: AppTheme.navy,
                        size: 22,
                      ),
                    ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _failed
              ? lecturerFailure(widget.language, _load)
              : filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _lecturers.isEmpty
                              ? tr(
                                  'Chưa có thông tin giảng viên.',
                                  'No lecturer information available.',
                                )
                              : tr(
                                  'Không tìm thấy giảng viên phù hợp.',
                                  'No matching lecturers found.',
                                ),
                          textAlign: TextAlign.center,
                          style: AppTheme.text(14, color: AppTheme.muted),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _lecturers.isEmpty ? _load : _search.clear,
                          child: Text(
                            _lecturers.isEmpty
                                ? tr('Tải lại', 'Reload')
                                : tr('Xóa tìm kiếm', 'Clear search'),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    key: PageStorageKey('lecturers-${widget.ownerUid}'),
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    itemCount: (filtered.length + 1) ~/ 2,
                    separatorBuilder: (_, i) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final first = index * 2;
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _card(filtered[first])),
                            const SizedBox(width: 12),
                            Expanded(
                              child: first + 1 < filtered.length
                                  ? _card(filtered[first + 1])
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
