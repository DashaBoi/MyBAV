import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../models/swap_models.dart';
import '../services/swap_api.dart';
import 'swap_ui.dart';
import 'swap_post_form.dart';

/// Body of HomePage; uses the existing student bottom navigation.
class SwapPage extends StatefulWidget {
  final String ownerUid, language;
  final VoidCallback onBack;
  const SwapPage({
    super.key,
    required this.ownerUid,
    required this.onBack,
    this.language = 'vi',
  });
  @override
  State<SwapPage> createState() => _SwapPageState();
}

class _SwapPageState extends State<SwapPage> with WidgetsBindingObserver {
  late final SwapApi _api;
  final _search = TextEditingController();
  SwapPageData? _data;
  Object? _error;
  bool _loading = true, _posting = false, _sheet = false, _fetching = false;
  String _tab = 'all';
  int _version = 0;
  Timer? _timer;
  String get language => _data?.language ?? widget.language;
  String tr(String vi, String en) => profileText(language, vi, en);
  @override
  void initState() {
    super.initState();
    _api = SwapApi(widget.ownerUid);
    _search.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_posting &&
          !_sheet &&
          !_loading &&
          !_fetching &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed)
        _load(silent: true);
    });
  }

  void _changed() {
    setState(() {});
  }

  @override
  void dispose() {
    _version++;
    _timer?.cancel();
    _search.removeListener(_changed);
    _search.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_posting && !_sheet)
      _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    final version = ++_version;
    _fetching = true;
    setState(() {
      if (!silent) _loading = true;
      _error = null;
    });
    try {
      final data = await _api.page();
      if (mounted && version == _version) setState(() => _data = data);
    } catch (e) {
      if (mounted && version == _version) setState(() => _error = e);
    } finally {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _fetching = false;
        });
    }
  }

  String error(Object e) =>
      swapMessage(e is SwapException ? e.code : 'SYSTEM_ERROR', language);
  void _result(SwapResult result) {
    profileNotice(
      context,
      swapMessage(
        result.reason.isNotEmpty && result.code == 'INVALIDATED'
            ? result.reason
            : result.code,
        language,
      ),
    );
  }

  String _ago(DateTime value) {
    final duration = (_data?.now ?? DateTime.now().toUtc()).difference(value);
    if (duration.inDays >= 1)
      return tr('${duration.inDays} ngày trước', '${duration.inDays} days ago');
    if (duration.inHours >= 1)
      return tr(
        '${duration.inHours} giờ trước',
        '${duration.inHours} hours ago',
      );
    if (duration.inMinutes >= 1)
      return tr(
        '${duration.inMinutes} phút trước',
        '${duration.inMinutes} minutes ago',
      );
    return tr('Vừa xong', 'Just now');
  }

  bool _matches(SwapSection? from, SwapSection? to, String person) {
    final q = _search.text.trim().toLowerCase();
    return '${from?.courseName ?? ''} ${from?.courseNameEn ?? ''} ${from?.courseCode ?? ''} ${from?.code ?? ''} ${to?.code ?? ''} $person'
        .toLowerCase()
        .contains(q);
  }

  Future<void> _proposalSheet(SwapProposal proposal) async {
    final owner = proposal.ownerId == widget.ownerUid;
    final from = owner ? proposal.from : proposal.to,
        to = owner ? proposal.to : proposal.from;
    bool working = false;
    String? failure;
    _sheet = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      barrierColor: AppTheme.navy.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> act(String action) async {
            if (working) return;
            update(() {
              working = true;
              failure = null;
            });
            try {
              final result = await _api.decide(proposal.id, action);
              if (!mounted) return;
              _result(result);
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (e) {
              if (ctx.mounted) update(() => failure = error(e));
            } finally {
              if (ctx.mounted) update(() => working = false);
            }
          }

          return PopScope(
            canPop: !working,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .9,
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      swapHandle(),
                      Text(
                        tr('Đề nghị đổi lớp', 'Class swap proposal'),
                        style: AppTheme.text(
                          18,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        owner
                            ? '${proposal.proposerName} · ${_ago(proposal.createdAt)}'
                            : tr('Đề nghị bạn đã gửi', 'Your proposal'),
                        style: AppTheme.text(
                          13,
                          color: AppTheme.muted,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      swapPair(from, to, language, detailed: true),
                      const SizedBox(height: 12),
                      Text(
                        swapState(proposal.status, language),
                        style: AppTheme.text(
                          12,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (proposal.status == 'pending') ...[
                        const SizedBox(height: 6),
                        Text(
                          '${tr('Hạn xác nhận', 'Confirm by')}: ${swapDeadline(proposal.expiresAt)} (UTC+7)',
                          style: AppTheme.text(11, color: AppTheme.muted),
                        ),
                        if (proposal.reason.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              swapMessage(proposal.reason, language),
                              style: AppTheme.text(12, color: AppTheme.error),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          tr(
                            'Đọc kỹ thông tin trước khi xác nhận.',
                            'Review the class details before confirming.',
                          ),
                          textAlign: TextAlign.center,
                          style: AppTheme.text(11, color: AppTheme.muted),
                        ),
                        const SizedBox(height: 12),
                        if (working)
                          const Center(child: CircularProgressIndicator())
                        else if (owner) ...[
                          swapButton(
                            tr('Xác nhận hoàn thành đổi', 'Confirm class swap'),
                            proposal.canConfirm ? () => act('accept') : null,
                            checked: true,
                          ),
                          const SizedBox(height: 10),
                          swapButton(
                            tr('Từ chối đề nghị', 'Decline proposal'),
                            () => act('decline'),
                            outlined: true,
                          ),
                        ] else
                          swapButton(
                            tr('Rút đề nghị', 'Withdraw proposal'),
                            () => act('withdraw'),
                            outlined: true,
                          ),
                      ],
                      if (failure != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            failure!,
                            style: AppTheme.text(12, color: AppTheme.error),
                          ),
                        ),
                      const SizedBox(height: 10),
                      swapButton(
                        tr('Đóng', 'Close'),
                        working ? null : () => Navigator.pop(ctx),
                        outlined: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    _sheet = false;
    await _load(silent: true);
  }

  Future<void> _postSheet(SwapPost post) async {
    if (post.ownerId == widget.ownerUid) {
      await _ownPost(post);
      return;
    }
    bool working = false;
    String? failure;
    _sheet = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      barrierColor: AppTheme.navy.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> send() async {
            if (working) return;
            update(() {
              working = true;
              failure = null;
            });
            try {
              final result = await _api.propose(post.id);
              if (!mounted) return;
              setState(() => _tab = 'for_me');
              _result(result);
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (e) {
              if (ctx.mounted) update(() => failure = error(e));
            } finally {
              if (ctx.mounted) update(() => working = false);
            }
          }

          return PopScope(
            canPop: !working,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .9,
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      swapHandle(),
                      Text(
                        tr('Đề nghị đổi lớp', 'Propose a class swap'),
                        style: AppTheme.text(
                          18,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${post.from?.name(language) ?? '—'} · ${post.from?.courseCode ?? ''}',
                        style: AppTheme.text(
                          13,
                          color: AppTheme.muted,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      swapPair(post.to, post.from, language, detailed: true),
                      const SizedBox(height: 10),
                      Text(
                        post.canPropose
                            ? tr('Đủ điều kiện đổi lớp', 'Eligible to swap')
                            : swapMessage(post.reason, language),
                        style: AppTheme.text(
                          12,
                          color: post.canPropose
                              ? AppTheme.navy
                              : AppTheme.error,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (failure != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            failure!,
                            style: AppTheme.text(12, color: AppTheme.error),
                          ),
                        ),
                      if (working)
                        const Center(child: CircularProgressIndicator())
                      else
                        swapButton(
                          tr('Gửi đề nghị', 'Send proposal'),
                          post.canPropose ? send : null,
                        ),
                      const SizedBox(height: 8),
                      Text(
                        tr(
                          'Người đăng có 7 ngày để xác nhận đề nghị.',
                          'The author has 7 days to confirm your proposal.',
                        ),
                        textAlign: TextAlign.center,
                        style: AppTheme.text(11, color: AppTheme.muted),
                      ),
                      const SizedBox(height: 10),
                      swapButton(
                        tr('Đóng', 'Close'),
                        working ? null : () => Navigator.pop(ctx),
                        outlined: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    _sheet = false;
    await _load(silent: true);
  }

  Future<void> _ownPost(SwapPost post) async {
    final proposals =
        _data!.proposals.where((r) => r.postId == post.id).toList()..sort(
          (a, b) => (a.status == 'pending' ? 0 : 1).compareTo(
            b.status == 'pending' ? 0 : 1,
          ),
        );
    _sheet = true;
    bool working = false;
    String? failure;
    final selected = await showModalBottomSheet<SwapProposal>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => PopScope(
          canPop: !working,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * .9,
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    swapHandle(),
                    Text(
                      tr('Bài bạn đã đăng', 'Your post'),
                      style: AppTheme.text(
                        18,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    swapPair(post.from, post.to, language, detailed: true),
                    const SizedBox(height: 12),
                    Text(
                      swapState(post.status, language),
                      style: AppTheme.text(12, color: AppTheme.muted),
                    ),
                    const SizedBox(height: 12),
                    if (proposals.isEmpty)
                      Text(
                        tr('Chưa có đề nghị.', 'No proposals yet.'),
                        style: AppTheme.text(13, color: AppTheme.muted),
                      ),
                    for (final proposal in proposals)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          onPressed: working
                              ? null
                              : () => Navigator.pop(ctx, proposal),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  proposal.proposerName,
                                  style: AppTheme.text(
                                    13,
                                    color: AppTheme.navy,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  swapState(proposal.status, language),
                                  style: AppTheme.text(
                                    11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (failure != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          failure!,
                          style: AppTheme.text(12, color: AppTheme.error),
                        ),
                      ),
                    if (working)
                      const Center(child: CircularProgressIndicator())
                    else if (post.status == 'open' || post.status == 'expired')
                      swapButton(
                        tr(
                          'Hủy bài và các đề nghị',
                          'Cancel post and proposals',
                        ),
                        () async {
                          update(() {
                            working = true;
                            failure = null;
                          });
                          try {
                            final result = await _api.cancel(post.id);
                            if (!mounted) return;
                            _result(result);
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            if (ctx.mounted) update(() => failure = error(e));
                          } finally {
                            if (ctx.mounted) update(() => working = false);
                          }
                        },
                        outlined: true,
                      ),
                    const SizedBox(height: 8),
                    swapButton(
                      tr('Đóng', 'Close'),
                      working ? null : () => Navigator.pop(ctx),
                      outlined: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    _sheet = false;
    if (selected != null)
      await _proposalSheet(selected);
    else
      await _load(silent: true);
  }

  Widget _postCard(SwapPost p) {
    final mine = p.ownerId == widget.ownerUid;
    return _card(
      p.from,
      p.to,
      p.ownerName,
      p.status,
      onTap: () => _postSheet(p),
      footer: mine
          ? tr(
              'Bạn đăng · ${_ago(p.createdAt)}',
              'You posted · ${_ago(p.createdAt)}',
            )
          : '${p.ownerName} · ${_ago(p.createdAt)}',
      button: mine
          ? (p.pendingCount > 0
                ? tr(
                    '${p.pendingCount} đề nghị mới',
                    '${p.pendingCount} new proposals',
                  )
                : p.status == 'open'
                ? tr('Chưa có đề nghị', 'No proposals')
                : swapState(p.status, language))
          : p.reason == 'ALREADY_PROPOSED'
          ? tr('Đã gửi đề nghị', 'Proposal sent')
          : p.status == 'open'
          ? tr('Đổi lớp', 'Swap class')
          : swapState(p.status, language),
      highlight: p.pendingCount > 0,
      canAct: mine ? p.pendingCount > 0 : p.canPropose,
    );
  }

  Widget _proposalCard(SwapProposal r) => _card(
    r.to,
    r.from,
    '',
    r.status,
    onTap: () => _proposalSheet(r),
    footer: '${tr('Bạn đã gửi', 'Sent')} · ${_ago(r.createdAt)}',
    button: swapState(r.status, language),
    canAct: r.status == 'pending',
  );
  Widget _card(
    SwapSection? from,
    SwapSection? to,
    String person,
    String status, {
    required VoidCallback onTap,
    required String footer,
    required String button,
    bool highlight = false,
    bool canAct = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: highlight
            ? Border.all(color: AppTheme.yellow, width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
            color: AppTheme.navy.withValues(alpha: .06),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      from?.name(language) ??
                          tr(
                            'Học phần không còn khả dụng',
                            'Course unavailable',
                          ),
                      style: AppTheme.text(
                        14,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (highlight) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1D6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          button,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: AppTheme.text(
                            9,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              swapPair(from, to, language, completed: status == 'completed'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      footer,
                      style: AppTheme.text(11, color: AppTheme.muted),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 114,
                    child: swapButton(
                      highlight ? tr('Xem đề nghị', 'View proposals') : button,
                      canAct ? onTap : null,
                      compact: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget _safe(Widget child) => ColoredBox(
    color: AppTheme.navy,
    child: SafeArea(
      bottom: false,
      child: ColoredBox(color: profileBackground, child: child),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (_posting && _data != null)
      return _safe(
        SwapPostForm(
          data: _data!,
          api: _api,
          onBack: () => setState(() => _posting = false),
          onPosted: (result) {
            setState(() {
              _posting = false;
              _tab = 'mine';
            });
            _result(result);
            _load();
          },
        ),
      );
    final data = _data;
    final sent =
        data?.proposals
            .where(
              (r) =>
                  r.proposerId == widget.ownerUid &&
                  _matches(r.to, r.from, r.proposerName),
            )
            .toList() ??
        <SwapProposal>[];
    final posts =
        data?.posts
            .where(
              (p) =>
                  _matches(p.from, p.to, p.ownerName) &&
                  (_tab == 'mine'
                      ? p.ownerId == widget.ownerUid
                      : _tab == 'for_me'
                      ? p.canPropose
                      : p.status == 'open'),
            )
            .toList() ??
        <SwapPost>[];
    return _safe(
      PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) widget.onBack();
        },
        child: ColoredBox(
          color: profileBackground,
          child: Column(
            children: [
              swapHeader(tr('Sàn đổi lớp', 'Class swaps'), widget.onBack),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  height: 42,
                  child: TextField(
                    controller: _search,
                    style: AppTheme.text(13, color: AppTheme.navy),
                    decoration: InputDecoration(
                      hintText: tr(
                        'Tìm môn học, mã lớp',
                        'Search course or class',
                      ),
                      hintStyle: AppTheme.text(
                        13,
                        color: const Color(0xFF757575),
                      ),
                      suffixIconConstraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 40,
                      ),
                      suffixIcon: Center(
                        widthFactor: 1,
                        child: swapAsset('search'),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFDCDCE2)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFDCDCE2)),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in [
                        ('for_me', tr('Cho tôi', 'For me')),
                        ('mine', tr('Đã đăng', 'My posts')),
                        ('all', tr('Tất cả', 'All')),
                      ])
                        SizedBox(
                          height: 36,
                          child: OutlinedButton(
                            onPressed: () => setState(() => _tab = entry.$1),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _tab == entry.$1
                                  ? AppTheme.yellow
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                              ),
                              side: BorderSide(
                                color: _tab == entry.$1
                                    ? AppTheme.yellow
                                    : AppTheme.navy,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              entry.$2,
                              style: AppTheme.text(
                                12,
                                color: AppTheme.navy,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    if (_loading && data == null)
                      const Center(child: CircularProgressIndicator())
                    else
                      RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 72),
                          children: [
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      error(_error!),
                                      style: AppTheme.text(
                                        13,
                                        color: AppTheme.error,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _load,
                                      child: Text(tr('Thử lại', 'Retry')),
                                    ),
                                  ],
                                ),
                              ),
                            if (_loading)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: LinearProgressIndicator(),
                              ),
                            if (_tab == 'for_me')
                              for (final r in sent) _proposalCard(r),
                            for (final p in posts) _postCard(p),
                            if (!_loading &&
                                _error == null &&
                                posts.isEmpty &&
                                (_tab != 'for_me' || sent.isEmpty))
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  tr(
                                    'Chưa có yêu cầu phù hợp.',
                                    'No matching requests.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: AppTheme.text(
                                    14,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Positioned(
                      right: 16,
                      bottom: 12,
                      child: Material(
                        color: AppTheme.yellow,
                        borderRadius: BorderRadius.circular(24),
                        elevation: 4,
                        child: InkWell(
                          onTap: data == null || _loading
                              ? null
                              : () => setState(() => _posting = true),
                          borderRadius: BorderRadius.circular(24),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Text(
                              tr('+ Đăng yêu cầu', '+ Post request'),
                              style: AppTheme.text(
                                13,
                                color: AppTheme.navy,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
