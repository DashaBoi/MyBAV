import 'package:mybav/core/localization/app_language.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';
import '../models/attendance_history_models.dart';
import '../models/attendance_models.dart' show attendanceErrorMessage;
import '../services/attendance_history_api.dart';
import '../services/attendance_api.dart' show AttendanceApiException;

class AttendanceHistoryPage extends StatefulWidget {
  const AttendanceHistoryPage({super.key});
  @override
  State<AttendanceHistoryPage> createState() => _AttendanceHistoryPageState();
}

class _AttendanceHistoryPageState extends State<AttendanceHistoryPage> {
  final _api = AttendanceHistoryApi();
  final _search = TextEditingController();
  List<HistorySection> _sections = [];
  List<HistoryLesson> _lessons = [];
  HistorySection? _section;
  HistoryLesson? _lesson;
  HistoryRoster? _roster;
  Map<String, String> _draft = {};
  String? _error, _highlightId;
  bool _loading = true, _saving = false;
  int _request = 0;
  OverlayEntry? _notice;
  Timer? _noticeTimer;
  static final _background = Color(0xFFF4F5FB);
  static final _statuses = ['present', 'late', 'absent', 'excused'];
  static List<String> get _labels => [
    AppLanguage.tr('Có mặt', 'Present'),
    AppLanguage.tr('Muộn', 'Late'),
    AppLanguage.tr('Vắng', 'Absent'),
    AppLanguage.tr('Nghỉ phép', 'Excused'),
  ];
  static final _colors = [
    Color(0xFF1B7A4A),
    AppTheme.yellow,
    Color(0xFFB3261E),
    Color(0xFF2563EB),
  ];
  int get _stage => _lesson != null
      ? 2
      : _section != null
      ? 1
      : 0;
  bool get _dirty =>
      _roster?.students.any((s) => _draft[s.uid] != s.status) ?? false;
  int get _present =>
      _draft.values.where((s) => s == 'present' || s == 'late').length;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _noticeTimer?.cancel();
    _notice?.remove();
    super.dispose();
  }

  Future<void> _load() async {
    final n = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_stage == 0) {
        final data = await _api.sections();
        if (!mounted || n != _request) return;
        _sections = data;
      } else if (_stage == 1) {
        final data = await _api.lessons(_section!.id);
        if (!mounted || n != _request) return;
        _lessons = data;
      } else {
        final data = await _api.roster(_lesson!.id);
        if (!mounted || n != _request) return;
        _roster = data;
        _draft = {for (final s in data.students) s.uid: s.status};
      }
      if (mounted && n == _request) setState(() => _loading = false);
    } catch (e) {
      if (mounted && n == _request)
        setState(() {
          _loading = false;
          _error = e is AttendanceApiException
              ? e.message
              : attendanceErrorMessage;
        });
    }
  }

  Future<bool> _leaveChanges() async {
    if (!_dirty) return true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          AppLanguage.tr('Bỏ thay đổi chưa lưu?', 'Discard unsaved changes?'),
        ),
        content: Text(
          AppLanguage.tr(
            'Các trạng thái bạn vừa sửa chưa được xác nhận.',
            'Your attendance changes have not been confirmed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppLanguage.tr('Tiếp tục sửa', 'Keep editing')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppLanguage.tr('Bỏ thay đổi', 'Discard changes')),
          ),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _back() async {
    if (_saving || !await _leaveChanges() || !mounted) return;
    ++_request;
    _search.clear();
    setState(() {
      if (_lesson != null) {
        _lesson = null;
        _roster = null;
        _draft = {};
      } else {
        _section = null;
      }
      _error = null;
    });
    _load();
  }

  void _notify(String message) {
    _noticeTimer?.cancel();
    _notice?.remove();
    _notice = OverlayEntry(
      builder: (c) => Positioned(
        top: MediaQuery.paddingOf(c).top + 8,
        left: 16,
        right: 16,
        child: Material(
          color: const Color(0xFF050848),
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 50,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.text(12),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_notice!);
    _noticeTimer = Timer(const Duration(seconds: 3), () {
      _notice?.remove();
      _notice = null;
    });
  }

  Future<void> _confirm() async {
    final roster = _roster;
    if (roster == null || _saving) return;
    final absent = _draft.values.where((s) => s == 'absent').length;
    final excused = _draft.values.where((s) => s == 'excused').length;
    final yes = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLanguage.tr('Xác nhận điểm danh', 'Confirm attendance'),
                style: AppTheme.text(
                  18,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                AppLanguage.tr(
                  '$_present/${roster.students.length} sinh viên có mặt hoặc đi muộn.\n$absent vắng · $excused nghỉ phép.',
                  '$_present/${roster.students.length} students present or late.\n$absent absent · $excused excused.',
                ),
                style: AppTheme.text(14, color: AppTheme.navy),
              ),
              const SizedBox(height: 8),
              Text(
                AppLanguage.tr(
                  'Xác nhận sẽ kết thúc phiên đang mở của buổi này.',
                  'Confirming will close the active session for this lesson.',
                ),
                style: AppTheme.text(12, color: AppTheme.muted),
              ),
              const SizedBox(height: 16),
              _button(
                AppLanguage.tr('Xác nhận', 'Confirm'),
                () => Navigator.pop(c, true),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(AppLanguage.tr('Quay lại', 'Back')),
              ),
            ],
          ),
        ),
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final result = await _api.confirm(roster, _draft);
      if (!mounted) return;
      setState(() {
        _roster = result;
        _draft = {for (final s in result.students) s.uid: s.status};
        _saving = false;
      });
      _notify(
        AppLanguage.tr(
          'Lưu điểm danh thành công',
          'Attendance saved successfully',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _notify(e is AttendanceApiException ? e.message : attendanceErrorMessage);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _stage == 0,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _back();
    },
    child: ColoredBox(
      color: _background,
      child: Column(
        children: [
          _header(),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator())
                : _error != null
                ? _failure()
                : _stage == 0
                ? _sectionList()
                : _stage == 1
                ? _lessonList()
                : _studentList(),
          ),
          if (_stage == 2 && _roster != null && !_loading && _error == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: _button(
                  _saving
                      ? AppLanguage.tr('Đang lưu…', 'Saving…')
                      : _roster!.confirmed && !_dirty
                      ? AppLanguage.tr('Đã xác nhận', 'Confirmed')
                      : AppLanguage.tr(
                          'Xác nhận điểm danh',
                          'Confirm attendance',
                        ),
                  _saving ||
                          !_roster!.canEdit ||
                          (_roster!.confirmed && !_dirty)
                      ? null
                      : _confirm,
                ),
              ),
            ),
        ],
      ),
    ),
  );
  Widget _header() {
    final title = _stage == 0
        ? AppLanguage.tr('Điểm danh', 'Attendance')
        : _stage == 1
        ? AppLanguage.tr('Chọn buổi / ca học', 'Select lesson / period')
        : _roster?.name ?? _section!.name;
    return ColoredBox(
      color: AppTheme.navy,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 72,
          child: Padding(
            padding: EdgeInsets.only(left: _stage == 0 ? 16 : 8, right: 16),
            child: Row(
              children: [
                if (_stage > 0)
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      onPressed: _saving ? null : _back,
                      icon: Center(
                        child: SvgPicture.asset(
                          'assets/icons/attendance_history/back.svg',
                        ),
                      ),
                    ),
                  ),
                if (_stage > 0) const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: _stage == 2 ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.text(
                          _stage == 2 ? 16 : 18,
                          weight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      if (_stage == 2)
                        Text(
                          AppLanguage.tr(
                            '${_lesson!.shortDate} Ca ${_lesson!.shift}',
                            '${_lesson!.shortDate} Period ${_lesson!.shift}',
                          ),
                          style: AppTheme.text(12),
                        ),
                    ],
                  ),
                ),
                if (_stage == 2 && _roster != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      '$_present/${_roster!.students.length}',
                      style: AppTheme.text(18, weight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _failure() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: AppTheme.text(14, color: AppTheme.navy),
          ),
          TextButton(
            onPressed: _load,
            child: Text(AppLanguage.tr('Thử lại', 'Retry')),
          ),
        ],
      ),
    ),
  );
  Widget _sectionList() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: EdgeInsets.all(16),
      physics: AlwaysScrollableScrollPhysics(),
      children: [
        Text(
          AppLanguage.tr('Chọn lớp học phần', 'Select a class'),
          style: AppTheme.text(
            16,
            color: AppTheme.navy,
            weight: FontWeight.w700,
          ),
        ),
        SizedBox(height: 12),
        if (_sections.isEmpty)
          _empty(
            AppLanguage.tr(
              'Chưa có lớp học phần đến tuần học.',
              'No classes have reached their teaching week yet.',
            ),
          ),
        for (final s in _sections)
          Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  setState(() {
                    _section = s;
                    _highlightId = null;
                  });
                  _load();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.title,
                        style: AppTheme.text(
                          14,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (s.classes.isNotEmpty)
                        Text(
                          s.classes,
                          style: AppTheme.text(
                            12,
                            color: AppTheme.muted,
                            weight: FontWeight.w600,
                          ),
                        ),
                      Text(
                        s.term,
                        style: AppTheme.text(
                          12,
                          color: AppTheme.muted,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
  Widget _lessonList() => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Text(
          _section!.title,
          style: AppTheme.text(
            16,
            color: AppTheme.navy,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        if (_lessons.isEmpty)
          _empty(
            AppLanguage.tr(
              'Chưa có buổi học đến tuần hiện tại.',
              'No lessons are available up to the current week.',
            ),
          ),
        for (final l in _lessons)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: (_highlightId ?? _lessons.first.id) == l.id
                  ? const Color(0xFFFFF1D6)
                  : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: (_highlightId ?? _lessons.first.id) == l.id
                      ? AppTheme.yellow
                      : Colors.transparent,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  setState(() {
                    _highlightId = l.id;
                    _lesson = l;
                    _search.clear();
                  });
                  _load();
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguage.tr(
                                '${l.shortDate} - Ca ${l.shift}',
                                '${l.shortDate} - Period ${l.shift}',
                              ),
                              style: AppTheme.text(
                                14,
                                color: AppTheme.navy,
                                weight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              l.state,
                              style: AppTheme.text(10, color: AppTheme.muted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${l.checkedIn}/${l.total}',
                        style: AppTheme.text(
                          18,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Center(
                          child: Transform.scale(
                            scaleX: -1,
                            child: SvgPicture.asset(
                              'assets/icons/attendance_history/chevron.svg',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
  String _normalizeSearch(String value) {
    var text = value.toLowerCase();

    final groups = {
      'a': 'àáảãạăằắẳẵặâầấẩẫậ',
      'e': 'èéẻẽẹêềếểễệ',
      'i': 'ìíỉĩị',
      'o': 'òóỏõọôồốổỗộơờớởỡợ',
      'u': 'ùúủũụưừứửữự',
      'y': 'ỳýỷỹỵ',
      'd': 'đ',
    };

    for (final entry in groups.entries) {
      for (final rune in entry.value.runes) {
        text = text.replaceAll(String.fromCharCode(rune), entry.key);
      }
    }

    return text
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Widget _studentList() {
    final roster = _roster;
    if (roster == null) return const SizedBox.shrink();

    final q = _normalizeSearch(_search.text);

    final students = roster.students.where((student) {
      final name = _normalizeSearch(student.name);
      final code = _normalizeSearch(student.code);

      return name.contains(q) || code.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: AppTheme.text(14, color: AppTheme.navy),
            decoration: InputDecoration(
              hintText: AppLanguage.tr(
                'Tìm tên hoặc mã sinh viên',
                'Search by student name or ID',
              ),
              hintStyle: AppTheme.text(14, color: AppTheme.hint),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              prefixIcon: Padding(
                padding: EdgeInsets.all(12),
                child: Center(
                  child: SvgPicture.asset(
                    'assets/icons/attendance_history/search.svg',
                  ),
                ),
              ),
              prefixIconConstraints: BoxConstraints(minWidth: 44, maxWidth: 44),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.yellow, width: 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppTheme.yellow, width: 2),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (int i = 0; i < 4; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: _colors[i],
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          'assets/icons/attendance_history/'
                          'legend_${_statuses[i]}.svg',
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _labels[i],
                      style: AppTheme.text(10, color: AppTheme.navy),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),

        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
          child: Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: _saving
                  ? null
                  : () async {
                      if (await _leaveChanges() && mounted) {
                        await _load();
                      }
                    },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(0, 36),
                foregroundColor: AppTheme.muted,
              ),
              child: Text(
                AppLanguage.tr('Tải lại danh sách', 'Reload roster'),
                style: AppTheme.text(15, color: AppTheme.muted),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: students.isEmpty ? 1 : students.length,
            itemBuilder: (c, index) {
              if (students.isEmpty)
                return _empty(
                  AppLanguage.tr(
                    'Không tìm thấy sinh viên.',
                    'No students found.',
                  ),
                );
              final s = students[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: LayoutBuilder(
                  builder: (c, constraints) {
                    final details = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: AppTheme.text(
                            12,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          s.code,
                          style: AppTheme.text(11, color: AppTheme.muted),
                        ),
                        if (s.cohort.isNotEmpty)
                          Text(
                            s.cohort,
                            style: AppTheme.text(10, color: AppTheme.muted),
                          ),
                      ],
                    );
                    final controls = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < 4; i++)
                          Padding(
                            padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                            child: _statusButton(
                              s.uid,
                              i,
                              roster.canEdit && !_saving,
                            ),
                          ),
                      ],
                    );
                    if (constraints.maxWidth < 290)
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          details,
                          const SizedBox(height: 8),
                          controls,
                        ],
                      );
                    return Row(
                      children: [
                        Expanded(child: details),
                        const SizedBox(width: 8),
                        controls,
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _statusButton(String uid, int i, bool enabled) {
    final selected = _draft[uid] == _statuses[i];
    final color = _colors[i];
    return Tooltip(
      message: _labels[i],
      child: Semantics(
        button: true,
        selected: selected,
        label: _labels[i],
        child: InkWell(
          onTap: enabled
              ? () => setState(() => _draft[uid] = _statuses[i])
              : null,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 32,
            height: 32,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: selected ? color : Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: color, width: selected ? 2 : 1),
            ),
            child: Center(
              child: SvgPicture.asset(
                'assets/icons/attendance_history/${_statuses[i]}.svg',
                colorFilter: ColorFilter.mode(
                  selected ? (i == 1 ? AppTheme.navy : Colors.white) : color,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(text, style: AppTheme.text(14, color: AppTheme.muted)),
  );
  Widget _button(String text, VoidCallback? tap) => FilledButton(
    onPressed: tap,
    style: FilledButton.styleFrom(
      backgroundColor: AppTheme.yellow,
      foregroundColor: AppTheme.navy,
      disabledBackgroundColor: const Color(0xFFDCDCE2),
      disabledForegroundColor: AppTheme.muted,
      minimumSize: const Size.fromHeight(44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Text(
      text,
      style: AppTheme.text(
        14,
        color: tap == null ? AppTheme.muted : AppTheme.navy,
        weight: FontWeight.w700,
      ),
    ),
  );
}
