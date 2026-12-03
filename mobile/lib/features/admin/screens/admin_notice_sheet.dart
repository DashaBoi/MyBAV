import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../models/admin_models.dart';
import '../services/admin_api.dart';
import 'admin_ui.dart';

Future<void> showAdminNotice(
  BuildContext context,
  AdminApi api,
  AdminCatalog catalog, {
  String? sectionId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: profileBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (ctx) => SizedBox(
      height: MediaQuery.sizeOf(ctx).height * .92,
      child: _AdminNotice(api: api, catalog: catalog, sectionId: sectionId),
    ),
  );
}

class _AdminNotice extends StatefulWidget {
  final AdminApi api;
  final AdminCatalog catalog;
  final String? sectionId;
  const _AdminNotice({
    required this.api,
    required this.catalog,
    this.sectionId,
  });
  @override
  State<_AdminNotice> createState() => _AdminNoticeState();
}

class _AdminNoticeState extends State<_AdminNotice> {
  final _title = TextEditingController(), _body = TextEditingController();
  late String _audience, _section;
  bool _busy = false, _sent = false;
  String? _error;
  int _recipients = 0;
  String tr(String vi, String en) =>
      profileText(widget.catalog.language, vi, en);
  @override
  void initState() {
    super.initState();
    _audience = widget.sectionId == null ? 'student' : 'section';
    _section = widget.sectionId ?? '';
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  String get audienceLabel => switch (_audience) {
    'all' => tr('Tất cả tài khoản', 'All accounts'),
    'lecturer' => tr('Giảng viên', 'Lecturers'),
    'section' =>
      widget.catalog.sections
              .where((s) => s.id == _section)
              .map((s) => s.code)
              .firstOrNull ??
          tr('Chưa chọn lớp', 'No class selected'),
    _ => tr('Sinh viên', 'Students'),
  };
  Future<void> _send() async {
    if (_busy || _sent) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (_title.text.trim().isEmpty ||
        _body.text.trim().isEmpty ||
        (_audience == 'section' && _section.isEmpty)) {
      setState(
        () => _error = tr(
          'Nhập tiêu đề, nội dung và chọn nhóm nhận.',
          'Enter a title, message and recipients.',
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          tr('Gửi thông báo?', 'Send notification?'),
          style: AppTheme.text(
            18,
            color: AppTheme.navy,
            weight: FontWeight.w700,
          ),
        ),
        content: Text(
          '${tr('Nhóm nhận', 'Recipients')}: $audienceLabel\n\n${_title.text.trim()}',
          style: AppTheme.text(14, color: AppTheme.navy),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Quay lại', 'Back')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Gửi', 'Send')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final count = await widget.api.publish(
        title: _title.text.trim(),
        body: _body.text.trim(),
        audience: _audience,
        sectionId: _audience == 'section' ? _section : null,
      );
      if (mounted)
        setState(() {
          _sent = true;
          _recipients = count;
        });
    } catch (e) {
      if (mounted)
        setState(() => _error = adminError(e, widget.catalog.language));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: SafeArea(
      top: false,
      child: Column(
        children: [
          adminHeader(
            tr('Tạo thông báo', 'Create notification'),
            onBack: _busy ? null : () => Navigator.pop(context),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                24 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: _sent
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          color: AppTheme.navy,
                          size: 52,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          tr(
                            'Đã gửi thông báo cho $_recipients tài khoản.',
                            'Notification sent to $_recipients accounts.',
                          ),
                          textAlign: TextAlign.center,
                          style: AppTheme.text(
                            16,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 20),
                        profileAction(
                          tr('Đóng', 'Close'),
                          () => Navigator.pop(context),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr('Nhóm nhận', 'Recipients'),
                          style: AppTheme.text(
                            13,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        adminSelect(
                          _audience,
                          [
                            ('student', tr('Sinh viên', 'Students')),
                            ('lecturer', tr('Giảng viên', 'Lecturers')),
                            ('all', tr('Tất cả tài khoản', 'All accounts')),
                            (
                              'section',
                              tr('Theo lớp học phần', 'Specific class'),
                            ),
                          ],
                          _busy ? null : (v) => setState(() => _audience = v),
                        ),
                        if (_audience == 'section') ...[
                          const SizedBox(height: 8),
                          adminSelect(
                            _section,
                            [
                              ('', tr('Chọn lớp', 'Select class')),
                              for (final s in widget.catalog.sections)
                                (s.id, s.code),
                            ],
                            _busy ? null : (v) => setState(() => _section = v),
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                          controller: _title,
                          enabled: !_busy,
                          maxLength: 180,
                          style: AppTheme.text(14, color: AppTheme.navy),
                          decoration: InputDecoration(
                            labelText: tr('Tiêu đề', 'Title'),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _body,
                          enabled: !_busy,
                          minLines: 5,
                          maxLines: 12,
                          maxLength: 4000,
                          style: AppTheme.text(14, color: AppTheme.navy),
                          decoration: InputDecoration(
                            labelText: tr('Nội dung', 'Message'),
                            alignLabelWithHint: true,
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              _error!,
                              style: AppTheme.text(13, color: AppTheme.error),
                            ),
                          ),
                        const SizedBox(height: 16),
                        if (_busy)
                          const Center(child: CircularProgressIndicator())
                        else
                          profileAction(
                            tr('Gửi thông báo', 'Send notification'),
                            _send,
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    ),
  );
}
