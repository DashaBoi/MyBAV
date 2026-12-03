import 'dart:convert';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../models/swap_models.dart';
import '../services/swap_api.dart';
import 'swap_ui.dart';

class SwapPostForm extends StatefulWidget {
  final SwapPageData data;
  final SwapApi api;
  final VoidCallback onBack;
  final ValueChanged<SwapResult> onPosted;
  const SwapPostForm({
    super.key,
    required this.data,
    required this.api,
    required this.onBack,
    required this.onPosted,
  });
  @override
  State<SwapPostForm> createState() => _SwapPostFormState();
}

class _SwapPostFormState extends State<SwapPostForm> {
  SwapSection? _from, _to;
  SwapEvaluation? _evaluation;
  String? _error;
  bool _checking = false, _busy = false;
  int _version = 0;
  final _tokens = <String, String>{};
  String _requestToken(String from, String to) => _tokens.putIfAbsent(
    '$from/$to',
    () => base64UrlEncode(
      List<int>.generate(18, (_) => Random.secure().nextInt(256)),
    ).replaceAll('=', ''),
  );
  String get language => widget.data.language;
  String tr(String vi, String en) => profileText(language, vi, en);
  @override
  void initState() {
    super.initState();
    if (widget.data.sources.isNotEmpty) _from = widget.data.sources.first;
  }

  @override
  void dispose() {
    _version++;
    super.dispose();
  }

  Future<void> _check() async {
    final from = _from, to = _to;
    if (from == null || to == null) return;
    final version = ++_version;
    setState(() {
      _checking = true;
      _evaluation = null;
      _error = null;
    });
    try {
      final evaluation = await widget.api.evaluate(from.id, to.id);
      if (mounted && version == _version)
        setState(() => _evaluation = evaluation);
    } catch (e) {
      if (mounted && version == _version)
        setState(
          () => _error = swapMessage(
            e is SwapException ? e.code : 'SYSTEM_ERROR',
            language,
          ),
        );
    } finally {
      if (mounted && version == _version) setState(() => _checking = false);
    }
  }

  Future<void> _chooseTarget() async {
    final from = _from;
    if (from == null || _busy) return;
    final targets = widget.data.targets
        .where(
          (s) =>
              s.courseId == from.courseId &&
              s.termId == from.termId &&
              s.id != from.id,
        )
        .toList();
    SwapSection? selection = _to;
    final result = await showModalBottomSheet<SwapSection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: AppTheme.navy.withValues(alpha: .6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .85,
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
                    tr('Chọn lớp muốn đổi sang', 'Choose the incoming class'),
                    style: AppTheme.text(
                      18,
                      color: AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${from.courseCode} · ${tr('Chỉ hiện lớp cùng học phần', 'Only classes of the same course')}',
                    style: AppTheme.text(12, color: AppTheme.muted),
                  ),
                  const SizedBox(height: 16),
                  if (targets.isEmpty)
                    Text(
                      tr(
                        'Chưa có lớp phù hợp để đổi.',
                        'No matching classes available.',
                      ),
                      style: AppTheme.text(13, color: AppTheme.muted),
                    ),
                  for (final target in targets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: selection?.id == target.id
                            ? AppTheme.pale
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => update(() => selection = target),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: selection?.id == target.id
                                    ? AppTheme.yellow
                                    : const Color(0xFFDCDCE2),
                                width: selection?.id == target.id ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${target.code} · ${target.rounds.map((r) => '${tr('Đợt', 'Round')} $r').join(', ')}',
                                        style: AppTheme.text(
                                          14,
                                          color: AppTheme.navy,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${swapSchedule(target, language)} · ${target.lecturerName}',
                                        style: AppTheme.text(
                                          11,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (selection?.id == target.id)
                                  swapAsset('radio')
                                else
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: const Color(0xFFDCDCE2),
                                        width: 2,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  swapButton(
                    tr('Chọn lớp này', 'Select this class'),
                    selection == null
                        ? null
                        : () => Navigator.pop(ctx, selection),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _to = result);
    await _check();
  }

  Future<void> _post() async {
    if (_busy ||
        _checking ||
        _evaluation?.allowed != true ||
        _from == null ||
        _to == null)
      return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.post(
        _from!.id,
        _to!.id,
        _requestToken(_from!.id, _to!.id),
      );
      if (mounted) widget.onPosted(result);
    } catch (e) {
      if (mounted)
        setState(
          () => _error = swapMessage(
            e is SwapException ? e.code : 'SYSTEM_ERROR',
            language,
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && !_busy) widget.onBack();
    },
    child: Column(
      children: [
        swapHeader(
          tr('Đăng yêu cầu đổi lớp', 'Post a class swap'),
          _busy ? null : widget.onBack,
          form: true,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                profileCard([
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr('Học phần', 'Course'),
                          style: AppTheme.text(
                            12,
                            color: AppTheme.navy,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFDCDCE2)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _from?.id,
                              isExpanded: true,
                              icon: swapAsset('chevron'),
                              hint: Text(
                                tr(
                                  'Chưa có lớp chính thức',
                                  'No official enrollment',
                                ),
                                style: AppTheme.text(12, color: AppTheme.muted),
                              ),
                              items: [
                                for (final source in widget.data.sources)
                                  DropdownMenuItem(
                                    value: source.id,
                                    child: Text(
                                      '${source.courseCode} · ${source.name(language)}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.text(
                                        13,
                                        color: AppTheme.navy,
                                      ),
                                    ),
                                  ),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (id) {
                                      setState(() {
                                        _from = widget.data.sources.firstWhere(
                                          (s) => s.id == id,
                                        );
                                        _to = null;
                                        _evaluation = null;
                                        _error = null;
                                        _checking = false;
                                        _version++;
                                      });
                                    },
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tr('Lớp đang học', 'Current class'),
                                style: AppTheme.text(
                                  12,
                                  color: AppTheme.navy,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                            swapAsset('lock'),
                            const SizedBox(width: 4),
                            Text(
                              tr('Từ lịch của bạn', 'From your timetable'),
                              style: AppTheme.text(9, color: AppTheme.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.navy,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _from == null
                                    ? '—'
                                    : '${_from!.code}${_from!.rounds.isEmpty ? '' : ' · ${_from!.rounds.map((round) => '${tr('Đợt', 'Round')} $round').join(', ')}'}',
                                style: AppTheme.text(
                                  14,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${swapSchedule(_from, language)}${_from == null ? '' : ' · ${_from!.lecturerName}'}',
                                style: AppTheme.text(11),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          tr('Lớp muốn đổi sang', 'Desired class'),
                          style: AppTheme.text(
                            12,
                            color: AppTheme.navy,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Material(
                          color: AppTheme.pale,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            onTap: _from == null || _busy
                                ? null
                                : _chooseTarget,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: AppTheme.navy,
                                  width: 1.5,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _to?.code ??
                                              tr(
                                                'Chọn lớp muốn đổi',
                                                'Choose a class',
                                              ),
                                          style: AppTheme.text(
                                            14,
                                            color: AppTheme.navy,
                                            weight: FontWeight.w700,
                                          ),
                                        ),
                                        if (_to != null)
                                          Text(
                                            '${swapSchedule(_to, language)} · ${_to!.lecturerName}',
                                            style: AppTheme.text(
                                              11,
                                              color: AppTheme.muted,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  swapAsset('chevron'),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1D6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      swapAsset('info'),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tr(
                            'Yêu cầu hiển thị trên sàn trong 1 tuần.',
                            'Posts remain on the board for 1 week.',
                          ),
                          style: AppTheme.text(11, color: AppTheme.navy),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_from == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      tr(
                        'Bạn cần có lớp đăng ký chính thức và còn lịch học sắp tới để đăng yêu cầu.',
                        'You need an official enrollment with upcoming lessons to post a request.',
                      ),
                      style: AppTheme.text(12, color: AppTheme.muted),
                    ),
                  ),
                if (_checking)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: LinearProgressIndicator(),
                  ),
                if (_evaluation != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _evaluation!.allowed
                          ? tr(
                              'Đủ điều kiện đăng yêu cầu.',
                              'Eligible to post.',
                            )
                          : swapMessage(_evaluation!.reason, language),
                      style: AppTheme.text(
                        12,
                        color: _evaluation!.allowed
                            ? AppTheme.navy
                            : AppTheme.error,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: AppTheme.text(12, color: AppTheme.error),
                    ),
                  ),
                const SizedBox(height: 12),
                if (_busy)
                  const Center(child: CircularProgressIndicator())
                else
                  swapButton(
                    tr('Đăng yêu cầu', 'Post request'),
                    _evaluation?.allowed == true && !_checking ? _post : null,
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
