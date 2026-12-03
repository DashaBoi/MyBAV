import 'package:mybav/core/localization/app_language.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';
import 'package:mybav/features/auth/models/app_user.dart';
import '../models/notification_models.dart';
import '../services/notification_api.dart';
import '../services/notification_store.dart';
import 'notification_detail_view.dart';

class NotificationsPage extends StatefulWidget {
  final AppUser profile;
  final NotificationStore store;
  const NotificationsPage({
    super.key,
    required this.profile,
    required this.store,
  });
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage>
    with WidgetsBindingObserver {
  List<NoticeItem> _items = [];
  String _category = 'all';
  String? _cursor, _error, _selected;
  bool _onlyUnread = false, _loading = true, _more = false, _marking = false;
  int _version = 0;
  Timer? _timer, _noticeTimer;
  OverlayEntry? _notice;
  bool get _lecturer => widget.profile.role == 'lecturer';
  bool get _admin => widget.profile.role == 'admin';
  List<({String label, String key})> get _filters => _lecturer
      ? [
          (label: AppLanguage.tr('Tất cả', 'All'), key: 'all'),
          (label: AppLanguage.tr('Lịch dạy', 'Teaching'), key: 'schedule'),
          (label: AppLanguage.tr('Sự kiện', 'Events'), key: 'activity'),
          (label: AppLanguage.tr('Hệ thống', 'System'), key: 'system'),
        ]
      : _admin
      ? [
          (label: AppLanguage.tr('Tất cả', 'All'), key: 'all'),
          (label: AppLanguage.tr('Yêu cầu', 'Requests'), key: 'requests'),
          (label: AppLanguage.tr('Sự kiện', 'Events'), key: 'activity'),
          (label: AppLanguage.tr('Hệ thống', 'System'), key: 'system'),
        ]
      : [
          (label: AppLanguage.tr('Tất cả', 'All'), key: 'all'),
          (label: AppLanguage.tr('Lịch học', 'Timetable'), key: 'schedule'),
          (
            label: AppLanguage.tr('Đăng ký', 'Register'),
            key: 'registration',
          ),
          (label: AppLanguage.tr('Hệ thống', 'System'), key: 'system'),
        ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_selected == null &&
          !_loading &&
          !_more &&
          !_marking &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        _load(silent: true);
    });
  }

  @override
  void dispose() {
    _version++;
    _timer?.cancel();
    _noticeTimer?.cancel();
    _notice?.remove();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _selected == null && !_marking)
      _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    // Preserve a loaded multi-page list; pull-to-refresh explicitly returns to its first page.
    if (silent && _items.length > 30) {
      await widget.store.refresh();
      return;
    }
    final version = ++_version;
    setState(() {
      _more = false;
      if (!silent) _loading = true;
    });
    try {
      final page = await widget.store.api.list(
        category: _category,
        unread: _onlyUnread,
      );
      if (!mounted || version != _version) return;
      setState(() {
        _items = page.items;
        _cursor = page.nextCursor;
        _error = null;
        _loading = false;
      });
      await widget.store.refresh();
    } catch (e) {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _error = e is NotificationException ? e.message : notificationError;
        });
    }
  }

  Future<void> _loadMore() async {
    if (_cursor == null || _more || _loading) return;
    final version = _version;
    setState(() => _more = true);
    try {
      final page = await widget.store.api.list(
        category: _category,
        unread: _onlyUnread,
        cursor: _cursor,
      );
      if (!mounted || version != _version) return;
      setState(() {
        final ids = _items.map((e) => e.id).toSet();
        _items.addAll(page.items.where((e) => !ids.contains(e.id)));
        _cursor = page.nextCursor;
        _more = false;
      });
    } catch (_) {
      if (mounted && version == _version) {
        setState(() => _more = false);
        _message(notificationError);
      }
    }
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

  Future<void> _readAll() async {
    if (_marking) return;
    setState(() => _marking = true);
    try {
      String? before;
      bool remaining = true;
      int batches = 0;
      while (remaining && mounted && batches < 20) {
        final result = await widget.store.api.readAll(before: before);
        before = result['before'];
        remaining = result['remaining'] == true;
        batches++;
      }
      if (!mounted) return;
      _message(
        remaining
            ? AppLanguage.tr(
                'Đã cập nhật một phần. Bấm lại để tiếp tục.',
                'Partially updated. Tap again to continue.',
              )
            : AppLanguage.tr(
                'Đã đánh dấu thông báo là đã đọc',
                'Notifications marked as read',
              ),
      );
      await _load();
    } catch (_) {
      if (mounted) _message(notificationError);
      await widget.store.refresh();
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  void _back() {
    setState(() => _selected = null);
    _load();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _selected == null,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _back();
    },
    child: _selected != null
        ? NotificationDetailView(
            key: ValueKey(_selected),
            id: _selected!,
            profile: widget.profile,
            store: widget.store,
            onBack: _back,
          )
        : ColoredBox(
            color: const Color(0xFFF4F5FB),
            child: Column(
              children: [
                ColoredBox(
                  color: AppTheme.navy,
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 72,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    AppLanguage.tr(
                                      'Thông báo',
                                      'Notifications',
                                    ),
                                    style: AppTheme.text(
                                      18,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _marking ? null : _readAll,
                                  child: Text(
                                    _marking
                                        ? AppLanguage.tr(
                                            'Đang cập nhật…',
                                            'Updating…',
                                          )
                                        : AppLanguage.tr(
                                            'Đánh dấu đã đọc',
                                            'Mark as read',
                                          ),
                                    style: AppTheme.text(
                                      12,
                                      color: AppTheme.yellow,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_lecturer)
                          Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: _filterRow(dark: true),
                          ),
                      ],
                    ),
                  ),
                ),
                if (!_lecturer)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: _filterRow(),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _marking
                            ? null
                            : () {
                                setState(() {
                                  _onlyUnread = !_onlyUnread;
                                  _more = false;
                                });
                                _load();
                              },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _onlyUnread
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              size: 16,
                              color: AppTheme.navy,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppLanguage.tr('Chưa đọc', 'Unread'),
                              style: AppTheme.text(11, color: AppTheme.navy),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _loading
                      ? Center(child: CircularProgressIndicator())
                      : _error != null
                      ? _failure()
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            children: [
                              if (_items.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 32,
                                  ),
                                  child: Text(
                                    _onlyUnread
                                        ? AppLanguage.tr(
                                            'Không có thông báo chưa đọc.',
                                            'No unread notifications.',
                                          )
                                        : AppLanguage.tr(
                                            'Chưa có thông báo trong mục này.',
                                            'No notifications in this category yet.',
                                          ),
                                    textAlign: TextAlign.center,
                                    style: AppTheme.text(
                                      14,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ),
                              for (int i = 0; i < _items.length; i++) ...[
                                if (!_admin &&
                                    (i == 0 ||
                                        noticeToday(_items[i].createdAt) !=
                                            noticeToday(
                                              _items[i - 1].createdAt,
                                            )))
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 4,
                                      bottom: 8,
                                    ),
                                    child: Text(
                                      noticeToday(_items[i].createdAt)
                                          ? AppLanguage.tr('HÔM NAY', 'TODAY')
                                          : AppLanguage.tr(
                                              'TRƯỚC ĐÓ',
                                              'EARLIER',
                                            ),
                                      style: AppTheme.text(
                                        11,
                                        color: AppTheme.muted,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _card(_items[i]),
                                ),
                              ],
                              if (_cursor != null)
                                TextButton(
                                  onPressed: _more ? null : _loadMore,
                                  child: Text(
                                    _more
                                        ? AppLanguage.tr(
                                            'Đang tải…',
                                            'Loading…',
                                          )
                                        : AppLanguage.tr(
                                            'Tải thêm',
                                            'Load more',
                                          ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
  );
  Widget _filterRow({bool dark = false}) => Row(
    children: [
      for (int i = 0; i < _filters.length; i++) ...[
        if (i > 0) SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 32,
            child: OutlinedButton(
              onPressed: _marking
                  ? null
                  : () {
                      setState(() {
                        _category = _filters[i].key;
                        _more = false;
                      });
                      _load();
                    },
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                backgroundColor: _category == _filters[i].key
                    ? AppTheme.yellow
                    : dark
                    ? Colors.transparent
                    : Colors.white,
                side: BorderSide(color: dark ? Colors.white38 : AppTheme.navy),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                _filters[i].label,
                style: AppTheme.text(
                  12,
                  color: _category == _filters[i].key || !dark
                      ? AppTheme.navy
                      : Colors.white,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
  Widget _card(NoticeItem item) {
    String asset;
    Color color;
    if (_admin) {
      asset = switch (item.category) {
        'requests' => 'admin_clipboard',
        'schedule' => 'admin_calendar',
        'activity' => 'admin_megaphone',
        _ => 'admin_bell',
      };
      color = AppTheme.pale;
    } else if (item.urgent) {
      asset = 'urgent';
      color = AppTheme.yellow;
    } else if (item.category == 'schedule') {
      asset = 'room';
      color = AppTheme.navy;
    } else {
      asset = item.type == 'continuation_reminder'
          ? 'clock'
          : item.category == 'activity'
          ? 'activity'
          : 'check';
      color = AppTheme.pale;
    }
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: item.urgent ? AppTheme.yellow : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _selected = item.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SvgPicture.asset(
                  'assets/icons/notifications/$asset.svg',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTheme.text(
                        12,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.summary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.text(11, color: AppTheme.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      noticeToday(item.createdAt)
                          ? noticeTime(item.createdAt)
                          : '${noticeDate(item.createdAt)} · ${noticeTime(item.createdAt)}',
                      style: AppTheme.text(10, color: const Color(0xFF6B6F99)),
                    ),
                  ],
                ),
              ),
              if (item.unread)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 4),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppTheme.yellow,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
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
}
