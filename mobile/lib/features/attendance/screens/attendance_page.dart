import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:mybav/app/app_theme.dart';
import '../models/attendance_models.dart';
import '../services/attendance_api.dart';
import 'attendance_history_page.dart';

class AttendancePage extends StatefulWidget {
  final String role;
  final VoidCallback? onDone;
  const AttendancePage({super.key, required this.role, this.onDone});
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> with WidgetsBindingObserver {
  final _api = AttendanceApi();
  final _code = TextEditingController();
  List<AttendanceLesson> _lessons = [];
  AttendanceLesson? _selected;
  AttendanceResult? _result;
  String? _loadError, _submitError;
  bool _loading = true, _busy = false, _choosingLesson = false;
  bool _foreground = true;
  int _cameraGeneration = 0;
  Timer? _timer;
  int _loadNumber = 0;
  bool get _student => widget.role == 'student';
  @override
  void initState() {
    super.initState();
    if (widget.role == 'lecturer') return;
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_foreground && !_busy && !_choosingLesson && _result == null) _load(silent: true);
    });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() => _foreground = state == AppLifecycleState.resumed);
    if (_foreground && !_busy) _load(silent: true);
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel(); _code.dispose(); super.dispose();
  }
  Future<void> _load({bool silent = false}) async {
    if (_choosingLesson) return;
    if (!{'student','lecturer'}.contains(widget.role)) {
      setState(() { _loading = false; _loadError = 'Chức năng dành cho sinh viên và giảng viên.'; });
      return;
    }
    final number = ++_loadNumber;
    if (!silent) setState(() { _loading = true; _loadError = null; });
    try {
      final lessons = await _api.today();
      if (!mounted || number != _loadNumber) return;
      AttendanceLesson? next;
      for (final l in lessons) {
        if (l.id == _selected?.id) next = l;
      }
      next ??= lessons.where((l) => l.withinWindow && !l.cancelled).firstOrNull;
      next ??= lessons.where((l) => !l.cancelled).firstOrNull;
      setState(() { _lessons = lessons; _selected = next; _loading = false; _loadError = null; });
    } catch (_) {
      if (mounted && number == _loadNumber) setState(() {
        _loading = false; _loadError = attendanceErrorMessage;
      });
    }
  }
  Future<void> _submit(String id, String method, String value) async {
    if (_busy || _result != null) return;
    setState(() { _busy = true; _submitError = null; });
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final result = await _api.checkIn(id, method, value);
      if (mounted) setState(() { _result = result; _busy = false; });
    } catch (e) {
      if (mounted) setState(() {
        _busy = false;
        _submitError = e is AttendanceApiException ? e.message : attendanceErrorMessage;
      });
    }
  }
  void _scan(BarcodeCapture capture) {
    if (_choosingLesson || _busy || _result != null || _submitError != null) return;
    final raw = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
    if (raw == null) return;
    final uri = Uri.tryParse(raw);
    final id = uri?.queryParameters['sessionId'];
    final token = uri?.queryParameters['token'];
    if (uri?.scheme != 'mybav' || uri?.host != 'attendance' || id == null || token == null) {
      setState(() => _submitError = 'Đây không phải mã điểm danh MyBAV.'); return;
    }
    final lesson = _lessons.where((l) => l.id == id).firstOrNull;
    if (lesson == null) {
      setState(() => _submitError = 'Mã QR không thuộc buổi học hôm nay của bạn.'); return;
    }
    setState(() => _selected = lesson);
    _submit(id, 'qr', token);
  }
  void _manual() {
    if (_choosingLesson || _busy || _selected == null) return;
    if (!RegExp(r'^\d{6}$').hasMatch(_code.text.trim())) {
      setState(() => _submitError = 'Vui lòng nhập đủ 6 số.'); return;
    }
    _submit(_selected!.id, 'code', _code.text.trim());
  }
  @override
  Widget build(BuildContext context) {
    if (widget.role == 'lecturer') return const AttendanceHistoryPage();
    final success = _result != null;
    return ColoredBox(color: success || !_student ? const Color(0xFFF4F5FB) : AppTheme.navy,
      child: SafeArea(bottom: false, child: _loading
        ? const Center(child: CircularProgressIndicator(color: AppTheme.yellow))
        : _loadError != null ? _error()
        : success ? _success()
        : _studentForm()));
  }
  Widget _header({bool dark = true}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(_student ? 'Điểm danh' : 'Phiên điểm danh',
      style: AppTheme.text(18, color: dark ? Colors.white : AppTheme.navy, weight: FontWeight.w700)));
  Widget _error() => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
    mainAxisSize: MainAxisSize.min, children: [
      Text(_loadError!, textAlign: TextAlign.center,
        style: AppTheme.text(14, color: _student ? Colors.white : AppTheme.navy)),
      TextButton(onPressed: _load, child: const Text('Thử lại', style: TextStyle(color: AppTheme.yellow))),
    ])));
  Widget _card(AttendanceLesson l, {bool selectable = false}) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
    child: Row(children: [
      Container(width: 40, height: 40,
        decoration: BoxDecoration(color: AppTheme.navy, borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.all(10),
        child: SvgPicture.asset('assets/icons/attendance/calendar.svg')),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.title, style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w700)),
        Text('${l.subtitle}\n${l.lecturerName}', style: AppTheme.text(11, color: AppTheme.muted)),
      ])),
      if (selectable) ...[
        const SizedBox(width: 6),
        const Icon(Icons.expand_more, color: AppTheme.navy, size: 22),
      ],
    ]));
  Future<void> _chooseLesson() async {
    if (_busy || _choosingLesson || _lessons.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    ++_loadNumber;
    final choices = List<AttendanceLesson>.of(_lessons);
    setState(() => _choosingLesson = true);
    try {
      final chosen = await showModalBottomSheet<AttendanceLesson>(
        context: context, isScrollControlled: true, backgroundColor: Colors.white,
        barrierColor: AppTheme.navy.withValues(alpha: .6),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (sheetContext) => FractionallySizedBox(heightFactor: .66,
          child: SafeArea(top: false, child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 40, height: 4,
                decoration: BoxDecoration(color: AppTheme.pale, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Text('Chọn buổi học',
                  style: AppTheme.text(18, color: AppTheme.navy, weight: FontWeight.w700))),
                IconButton(onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close, color: AppTheme.navy)),
              ]),
              const SizedBox(height: 8),
              Expanded(child: ListView.separated(
                itemCount: choices.length,
                separatorBuilder: (_, index) => const SizedBox(height: 10),
                itemBuilder: (_, index) {
                  final lesson = choices[index];
                  final selected = lesson.id == _selected?.id;
                  return Material(
                    color: selected ? const Color(0xFFFFF1D6) : const Color(0xFFF4F5FB),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: selected ? AppTheme.yellow : Colors.transparent)),
                    child: InkWell(
                      onTap: lesson.cancelled ? null : () => Navigator.pop(sheetContext, lesson),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(lesson.title, style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(lesson.subtitle, style: AppTheme.text(11, color: AppTheme.muted)),
                          Text(lesson.lecturerName, style: AppTheme.text(11, color: AppTheme.muted)),
                          if (lesson.cancelled) Text('Buổi học đã hủy', style: AppTheme.text(11, color: AppTheme.error)),
                        ])),
                        const SizedBox(width: 8),
                        Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: lesson.cancelled ? AppTheme.hint : AppTheme.navy, size: 22),
                      ])),
                    ),
                  );
                },
              )),
            ]),
          )),
        ),
      );
      if (!mounted) return;
      if (chosen != null && chosen.id != _selected?.id) {
        setState(() {
          _selected = chosen;
          _code.clear();
          _submitError = null;
        });
      }
    } finally {
      if (mounted) setState(() { _choosingLesson = false; _cameraGeneration++; });
    }
  }
  Widget _studentForm() => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(),
      if (_lessons.isEmpty) ...[
        const SizedBox(height: 40),
        Text('Hôm nay bạn không có lịch học.', textAlign: TextAlign.center, style: AppTheme.text(14)),
        TextButton(onPressed: _load, child: const Text('Tải lại', style: TextStyle(color: AppTheme.yellow))),
      ] else ...[
        if (_selected != null)
          Semantics(button: true, label: 'Chọn buổi học để điểm danh',
            child: Material(color: Colors.white, borderRadius: BorderRadius.circular(12),
              child: InkWell(onTap: _busy || _choosingLesson ? null : _chooseLesson,
                borderRadius: BorderRadius.circular(12),
                child: _card(_selected!, selectable: true)))),
        const SizedBox(height: 12),
        Center(child: SizedBox(width: 196, height: 196, child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(fit: StackFit.expand, children: [
            if (!_choosingLesson && !_busy && _submitError == null && _foreground)
              MobileScanner(key: ValueKey(_cameraGeneration), onDetect: _scan,
                errorBuilder: (_, error) => ColoredBox(color: const Color(0xFF1B2080),
                  child: Center(child: Padding(padding: const EdgeInsets.all(12),
                    child: Text('Không mở được camera.\nCho phép Camera trong Cài đặt hoặc nhập mã số bên dưới.',
                      textAlign: TextAlign.center, style: AppTheme.text(12)))))),
            if (_busy) const ColoredBox(color: Color(0xFF1B2080),
              child: Center(child: CircularProgressIndicator(color: AppTheme.yellow))),
            if (_submitError != null) const ColoredBox(color: Color(0xFF1B2080),
              child: Icon(Icons.qr_code_scanner, size: 64, color: AppTheme.yellow)),
            IgnorePointer(child: CustomPaint(painter: _ScannerFrame())),
          ])))),
        const SizedBox(height: 10),
        Text('Đưa mã QR trên màn hình giảng viên vào khung', textAlign: TextAlign.center,
          style: AppTheme.text(12)),
        if (_submitError != null) ...[
          const SizedBox(height: 10),
          Text(_submitError!, textAlign: TextAlign.center,
            style: AppTheme.text(12, color: AppTheme.yellow)),
          TextButton(onPressed: () => setState(() { _submitError = null; _cameraGeneration++; }),
            child: const Text('Quét lại', style: TextStyle(color: AppTheme.yellow))),
        ],
        const SizedBox(height: 12),
        Row(children: [const Expanded(child: Divider(color: Colors.white24)),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text('hoặc nhập mã số', style: AppTheme.text(11))),
          const Expanded(child: Divider(color: Colors.white24))]),
        const SizedBox(height: 12),
        Text('Mã điểm danh (6 số)', style: AppTheme.text(12, weight: FontWeight.w600)),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: TextField(controller: _code, enabled: !_busy,
            keyboardType: TextInputType.number, textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            textAlign: TextAlign.center,
            style: AppTheme.text(20, color: AppTheme.navy, weight: FontWeight.w700).copyWith(letterSpacing: 5),
            decoration: InputDecoration(hintText: '– – – – – –', filled: true, fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
            onSubmitted: (_) => _manual())),
          const SizedBox(width: 8),
          SizedBox(width: 104, height: 50, child: _button('Xác nhận', _busy ? null : _manual)),
        ]),
      ],
    ]));
  Widget _success() {
    final r = _result!;
    return SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(color: AppTheme.navy, padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(children: [Align(alignment: Alignment.centerLeft, child: _header()),
          if (_selected != null) _card(_selected!), const SizedBox(height: 28),
          Container(width: 72, height: 72, padding: const EdgeInsets.all(22),
            decoration: const BoxDecoration(color: AppTheme.yellow, shape: BoxShape.circle),
            child: SvgPicture.asset('assets/icons/attendance/check.svg'))])),
      Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Điểm danh thành công', textAlign: TextAlign.center,
          style: AppTheme.text(22, color: AppTheme.navy, weight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('Kết quả điểm danh của bạn đã được ghi nhận.', textAlign: TextAlign.center,
          style: AppTheme.text(13, color: AppTheme.muted)),
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            _resultRow('Thời gian', '${attendanceTime(r.checkedInAt)} · ${_selected?.date ?? ''}'),
            const Divider(), _resultRow('Trạng thái', r.label),
          ])),
        const SizedBox(height: 20),
        SizedBox(height: 48, child: _button('Xong', widget.onDone ?? () => setState(() {
          _result = null; _submitError = null; _code.clear(); _cameraGeneration++;
        }))),
      ])),
    ]));
  }
  Widget _resultRow(String label, String value) => Row(children: [
    Text(label, style: AppTheme.text(12, color: AppTheme.muted)), const SizedBox(width: 8),
    Expanded(child: Text(value, textAlign: TextAlign.right,
      style: AppTheme.text(13, color: AppTheme.navy, weight: FontWeight.w700))),
  ]);
  Widget _button(String label, VoidCallback? tap) => FilledButton(onPressed: tap,
    style: FilledButton.styleFrom(backgroundColor: AppTheme.yellow, foregroundColor: AppTheme.navy,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, softWrap: false,
      style: AppTheme.text(14, color: AppTheme.navy, weight: FontWeight.w700))));
}

class _ScannerFrame extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = AppTheme.yellow..strokeWidth = 4..style = PaintingStyle.stroke;
    const n = 36.0;
    for (final point in [const Offset(2,2), Offset(size.width-2,2), Offset(2,size.height-2), Offset(size.width-2,size.height-2)]) {
      final dx = point.dx < size.width/2 ? n : -n;
      final dy = point.dy < size.height/2 ? n : -n;
      canvas.drawPath(Path()..moveTo(point.dx,point.dy+dy)..lineTo(point.dx,point.dy)..lineTo(point.dx+dx,point.dy),p);
    }
    canvas.drawLine(Offset(20,size.height/2),Offset(size.width-20,size.height/2),Paint()..color=AppTheme.yellow..strokeWidth=2);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
