import 'package:mybav/core/localization/app_language.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:mybav/app/app_theme.dart';
import 'package:mybav/features/auth/models/app_user.dart';
import '../models/notification_models.dart';
import '../services/notification_api.dart';
import '../services/notification_store.dart';
import 'notification_lesson_page.dart';

class NotificationDetailView extends StatefulWidget {
  final String id;
  final AppUser profile;
  final NotificationStore store;
  final VoidCallback onBack;
  const NotificationDetailView({
    super.key,
    required this.id,
    required this.profile,
    required this.store,
    required this.onBack,
  });
  @override
  State<NotificationDetailView> createState() => _NotificationDetailViewState();
}

class _NotificationDetailViewState extends State<NotificationDetailView> {
  NoticeDetail? _detail;
  String? _error;
  bool _loading = true, _readFailed = false;
  int _version = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final version = ++_version;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.store.api.detail(widget.id);
      if (!mounted || version != _version) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
      if (detail.item.unread) await _markRead();
    } catch (e) {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _error = e is NotificationException ? e.message : notificationError;
        });
    }
  }

  Future<void> _markRead() async {
    try {
      await widget.store.api.read(widget.id);
      await widget.store.refresh();
      if (mounted) setState(() => _readFailed = false);
    } catch (_) {
      if (mounted) setState(() => _readFailed = true);
    }
  }

  Future<void> _open(String? value) async {
    final uri = Uri.tryParse(value ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return;
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication))
        throw StateError('Cannot open URL');
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLanguage.tr(
                'Chưa mở được liên kết. Vui lòng thử lại sau.',
                'Could not open the link. Please try again later.',
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail, lesson = detail?.lesson;
    return ColoredBox(
      color: const Color(0xFFF4F5FB),
      child: Column(
        children: [
          ColoredBox(
            color: AppTheme.navy,
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 72,
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: IconButton(
                        onPressed: widget.onBack,
                        icon: Center(
                          child: SvgPicture.asset(
                            'assets/icons/notifications/back.svg',
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        AppLanguage.tr(
                          'Chi tiết thông báo',
                          'Notification details',
                        ),
                        style: AppTheme.text(18, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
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
                  )
                : detail == null
                ? const SizedBox.shrink()
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _card(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(
                                      color: AppTheme.navy,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      'HVNH',
                                      style: AppTheme.text(
                                        8,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      AppLanguage.tr(
                                        'Học viện Ngân hàng · ${noticeTime(detail.item.createdAt)}, ${noticeDate(detail.item.createdAt)}',
                                        'Banking Academy · ${noticeTime(detail.item.createdAt)}, ${noticeDate(detail.item.createdAt)}',
                                      ),
                                      style: AppTheme.text(
                                        11,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                detail.item.title,
                                style: AppTheme.text(
                                  16,
                                  color: AppTheme.navy,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_readFailed)
                          TextButton(
                            onPressed: _markRead,
                            child: Text(
                              AppLanguage.tr(
                                'Chưa cập nhật được trạng thái đã đọc. Thử lại',
                                'Could not mark as read. Retry',
                              ),
                            ),
                          ),
                        if (lesson != null) ...[
                          const SizedBox(height: 16),
                          _card(
                            Column(
                              children: [
                                _row('Lớp', lesson.sectionCode),
                                _row('Môn', lesson.courseName),
                                _row(
                                  AppLanguage.tr('Ngày / ca', 'Date / period'),
                                  AppLanguage.tr(
                                    '${lesson.date} · Ca ${lesson.shift}',
                                    '${lesson.date} · Period ${lesson.shift}',
                                  ),
                                ),
                                _row('Phòng', lesson.room),
                                if (lesson.note.trim().isNotEmpty)
                                  _row(
                                    AppLanguage.tr('Ghi chú', 'Note'),
                                    lesson.note,
                                  ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _card(
                          detail.content.trim().isEmpty
                              ? Text(
                                  detail.item.summary,
                                  style: AppTheme.text(
                                    14,
                                    color: AppTheme.navy,
                                  ),
                                )
                              : Html(
                                  data: detail.content,
                                  onLinkTap: (url, attributes, element) =>
                                      _open(url),
                                  style: {
                                    'body': Style(
                                      margin: Margins.zero,
                                      color: AppTheme.navy,
                                      fontFamily: AppTheme.text(14).fontFamily,
                                      fontSize: FontSize(14),
                                    ),
                                    'a': Style(
                                      color: AppTheme.navy,
                                      textDecoration: TextDecoration.underline,
                                    ),
                                  },
                                ),
                        ),
                        if (detail.attachments.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            AppLanguage.tr('Tệp đính kèm', 'Attachments'),
                            style: AppTheme.text(
                              14,
                              color: AppTheme.navy,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final attachment in detail.attachments)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _card(
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (attachment.image)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxHeight: 320,
                                            ),
                                            child: Image.network(
                                              attachment.url,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, error, stack) =>
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                          16,
                                                        ),
                                                    child: Text(
                                                      AppLanguage.tr(
                                                        'Không tải được ảnh.',
                                                        'Could not load the image.',
                                                      ),
                                                      style: AppTheme.text(
                                                        12,
                                                        color: AppTheme.muted,
                                                      ),
                                                    ),
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    InkWell(
                                      onTap: () => _open(attachment.url),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.attach_file,
                                              color: AppTheme.navy,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                attachment.name,
                                                style: AppTheme.text(
                                                  13,
                                                  color: AppTheme.navy,
                                                  weight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const Icon(
                                              Icons.open_in_new,
                                              color: AppTheme.navy,
                                              size: 18,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
          ),
          if (!_loading && _error == null && lesson != null)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NotificationLessonPage(
                        profile: widget.profile,
                        lesson: lesson,
                      ),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.yellow,
                    foregroundColor: AppTheme.navy,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/icons/notifications/calendar_detail.svg',
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppLanguage.tr('Xem trong lịch', 'View in timetable'),
                        style: AppTheme.text(
                          16,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 86,
          child: Text(label, style: AppTheme.text(12, color: AppTheme.muted)),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.text(
              13,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
