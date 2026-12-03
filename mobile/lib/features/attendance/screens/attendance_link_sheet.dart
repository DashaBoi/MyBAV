import 'package:mybav/core/localization/app_language.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:mybav/app/app_theme.dart';
import 'package:mybav/core/config/attendance_display_config.dart';
import '../models/attendance_models.dart';
import '../services/attendance_api.dart';

Future<void> showAttendanceLinkSheet(
  BuildContext context, {
  required String lessonId,
  required String title,
  required String subtitle,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: AppTheme.navy.withValues(alpha: .6),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .9),
      child: AttendanceLinkPanel(
        lessonId: lessonId,
        title: title,
        subtitle: subtitle,
        autoOpen: true,
        onDismiss: () => Navigator.pop(c),
      ),
    ),
  );
}

class AttendanceLinkPanel extends StatefulWidget {
  final String lessonId, title, subtitle;
  final bool autoOpen;
  final VoidCallback onDismiss;
  const AttendanceLinkPanel({
    super.key,
    required this.lessonId,
    required this.title,
    required this.subtitle,
    required this.onDismiss,
    this.autoOpen = false,
  });
  @override
  State<AttendanceLinkPanel> createState() => _AttendanceLinkPanelState();
}

class _AttendanceLinkPanelState extends State<AttendanceLinkPanel>
    with WidgetsBindingObserver {
  final _api = AttendanceApi();
  AttendanceSession? _session;
  String? _error;
  bool _loading = true, _busy = false, _foreground = true, _refreshing = false;
  int _version = 0;
  Timer? _poll, _noticeTimer;
  OverlayEntry? _notice;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load(initial: true);
    _poll = Timer.periodic(const Duration(seconds: 8), (_) {
      if (_foreground && !_busy && !_loading) _load();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _noticeTimer?.cancel();
    _notice?.remove();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && !_busy && !_loading) _load();
  }

  void _message(String text) {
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
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Text(
                  text,
                  maxLines: 2,
                  textAlign: TextAlign.center,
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

  Future<void> _load({bool initial = false}) async {
    if (_busy || _refreshing) return;
    _refreshing = true;
    final version = ++_version;
    try {
      var s = await _api.session(widget.lessonId);
      if (initial && widget.autoOpen && !s.isOpen) {
        if (!mounted || version != _version) return;
        s = await _api.open(widget.lessonId);
      }
      if (mounted && version == _version)
        setState(() {
          _session = s;
          _loading = false;
          _error = null;
        });
    } catch (e) {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _error = e is AttendanceApiException
              ? e.message
              : attendanceErrorMessage;
        });
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _open() async {
    if (_busy) return;
    ++_version;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = await _api.open(widget.lessonId);
      if (mounted)
        setState(() {
          _session = s;
          _busy = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          _busy = false;
          _error = e is AttendanceApiException
              ? e.message
              : attendanceErrorMessage;
        });
    }
  }

  Future<void> _closeSession() async {
    if (_busy) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          AppLanguage.tr(
            'Kết thúc phiên điểm danh?',
            'End attendance session?',
          ),
        ),
        content: Text(
          AppLanguage.tr(
            'Sinh viên sẽ không thể gửi điểm danh khi phiên đã đóng.',
            'Students will no longer be able to check in after the session ends.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppLanguage.tr('Quay lại', 'Back')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppLanguage.tr('Kết thúc', 'End')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    ++_version;
    setState(() => _busy = true);
    try {
      final s = await _api.close(widget.lessonId);
      if (mounted) {
        setState(() {
          _session = s;
          _busy = false;
          _error = null;
        });
        _message(
          AppLanguage.tr(
            'Đã kết thúc phiên điểm danh',
            'Attendance session ended',
          ),
        );
      }
    } catch (e) {
      if (mounted)
        setState(() {
          _busy = false;
          _error = e is AttendanceApiException
              ? e.message
              : attendanceErrorMessage;
        });
    }
  }

  String? _displayUrl() {
    final raw = _session?.qrPayload;
    if (raw == null) return null;
    final qr = Uri.tryParse(raw);
    final id = qr?.queryParameters['sessionId'],
        token = qr?.queryParameters['token'];
    if (id == null || token == null) return null;
    return Uri.parse(AttendanceDisplayConfig.baseUrl)
        .resolve('/attendance/display.html')
        .replace(
          fragment: Uri(
            queryParameters: {'sessionId': id, 'token': token},
          ).query,
        )
        .toString();
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final url = _displayUrl() ?? '';
    final visible = s?.isOpen == true && _error == null && url.isNotEmpty;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.pale,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.title,
              style: AppTheme.text(
                18,
                color: AppTheme.navy,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              style: AppTheme.text(12, color: AppTheme.muted),
            ),
            const SizedBox(height: 12),
            if (_loading)
              Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  style: AppTheme.text(13, color: AppTheme.error),
                ),
              ),
            if (visible) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.pale,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Tooltip(
                        message: url,
                        child: Text(
                          url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.text(12, color: AppTheme.navy),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 36,
                      child: OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(text: url),
                                );
                                if (mounted)
                                  _message(
                                    AppLanguage.tr(
                                      'Đã sao chép link điểm danh',
                                      'Attendance link copied',
                                    ),
                                  );
                              },
                        style: _outlineStyle(),
                        child: Text(
                          AppLanguage.tr('Sao chép', 'Copy'),
                          style: AppTheme.text(
                            12,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                AppLanguage.tr(
                  'Mã số: ${s!.formattedCode}',
                  'Code: ${s!.formattedCode}',
                ),
                textAlign: TextAlign.center,
                style: AppTheme.text(
                  22,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 44,
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          try {
                            await Share.share(
                              AppLanguage.tr(
                                '${widget.title}\n$url\nMã số: ${s.formattedCode}',
                                '${widget.title}\n$url\nCode: ${s.formattedCode}',
                              ),
                              subject: AppLanguage.tr(
                                'MyBAV · Điểm danh',
                                'MyBAV · Attendance',
                              ),
                            );
                          } catch (_) {
                            if (mounted)
                              _message(
                                AppLanguage.tr(
                                  'Chưa mở được chia sẻ. Bạn có thể sao chép link.',
                                  'Could not open sharing. You can copy the link instead.',
                                ),
                              );
                          }
                        },
                  style: _primaryStyle(),
                  child: Text(
                    AppLanguage.tr('Chia sẻ link', 'Share link'),
                    style: AppTheme.text(
                      14,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppLanguage.tr(
                        '${s.checkedIn}/${s.total} đã điểm danh',
                        '${s.checkedIn}/${s.total} checked in',
                      ),
                      style: AppTheme.text(11, color: AppTheme.muted),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _closeSession,
                    child: Text(
                      AppLanguage.tr('Kết thúc phiên', 'End session'),
                      style: AppTheme.text(
                        11,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (!_loading && !visible && _error == null) ...[
              Text(
                s?.status == 'closed'
                    ? AppLanguage.tr(
                        'Phiên điểm danh đã đóng.',
                        'Attendance session is closed.',
                      )
                    : AppLanguage.tr(
                        'Chưa có phiên điểm danh.',
                        'No attendance session yet.',
                      ),
                style: AppTheme.text(13, color: AppTheme.muted),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 44,
                child: FilledButton(
                  onPressed: _busy ? null : _open,
                  style: _primaryStyle(),
                  child: Text(
                    s?.status == 'closed'
                        ? AppLanguage.tr('Mở lại phiên', 'Reopen session')
                        : 'Tạo link điểm danh',
                    style: AppTheme.text(
                      14,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
            if (_error != null)
              TextButton(
                onPressed: _busy ? null : _open,
                child: Text(
                  AppLanguage.tr(
                    'Thử tạo link lại',
                    'Try creating the link again',
                  ),
                ),
              ),
            if (_busy)
              Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: widget.onDismiss,
                style: _outlineStyle(),
                child: Text(
                  'Đóng',
                  style: AppTheme.text(
                    14,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _outlineStyle() => OutlinedButton.styleFrom(
    foregroundColor: AppTheme.navy,
    backgroundColor: Colors.white,
    side: const BorderSide(color: AppTheme.navy),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );
  ButtonStyle _primaryStyle() => FilledButton.styleFrom(
    backgroundColor: AppTheme.yellow,
    foregroundColor: AppTheme.navy,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );
}
