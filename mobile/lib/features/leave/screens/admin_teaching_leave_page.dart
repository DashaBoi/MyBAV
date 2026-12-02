import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../../schedule/models/calendar_models.dart' show shortDate;
import '../models/teaching_leave_models.dart';
import '../services/teaching_leave_api.dart';
import 'teaching_leave_form.dart';

/// Body widget: place inside the existing admin HomePage; no duplicate bottom nav.
class AdminTeachingLeavePage extends StatefulWidget {
  final VoidCallback onBack;
  final String language;
  const AdminTeachingLeavePage({
    super.key,
    required this.onBack,
    this.language = 'vi',
  });
  @override
  State<AdminTeachingLeavePage> createState() => _AdminTeachingLeavePageState();
}

class _AdminTeachingLeavePageState extends State<AdminTeachingLeavePage> {
  final _api = TeachingLeaveApi();
  TeachingLeavePageData? _page;
  Object? _error;
  bool _loading = true;
  String get language => _page?.language ?? widget.language;
  String tr(String vi, String en) => profileText(language, vi, en);
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _api.pending();
      if (mounted) setState(() => _page = page);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: profileBackground,
    child: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Container(
            color: AppTheme.navy,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: widget.onBack,
                  icon: const Icon(
                    Icons.arrow_back_ios_new,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                Expanded(
                  child: Text(
                    tr('Báo nghỉ giảng dạy', 'Teaching absence reports'),
                    style: AppTheme.text(16, weight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh, color: Colors.white),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            teachingLeaveError(_error!, language),
                            style: AppTheme.text(14, color: AppTheme.navy),
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: _load,
                            child: Text(tr('Thử lại', 'Retry')),
                          ),
                        ],
                      ),
                    ),
                  )
                : _page!.items.isEmpty
                ? Center(
                    child: Text(
                      tr(
                        'Không có báo nghỉ chờ cập nhật lịch bù.',
                        'No absence reports awaiting a makeup schedule.',
                      ),
                      style: AppTheme.text(14, color: AppTheme.muted),
                      textAlign: TextAlign.center,
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_page!.hasMore)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              tr(
                                'Đang hiển thị tối đa 100 báo nghỉ. Xử lý xong và tải lại để xem tiếp.',
                                'Showing up to 100 reports. Process these and refresh to see more.',
                              ),
                              style: AppTheme.text(12, color: AppTheme.muted),
                            ),
                          ),
                        for (final d in _page!.items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: profileCard([
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      '${d.sectionCode} · ${d.courseName}',
                                      style: AppTheme.text(
                                        14,
                                        color: AppTheme.navy,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      d.lecturerName,
                                      style: AppTheme.text(
                                        12,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${tr('Buổi nghỉ', 'Cancelled')}: ${shortDate(DateTime.parse(d.original.date))}/${DateTime.parse(d.original.date).year} · ${tr('Ca', 'Period')} ${d.original.shift}',
                                      style: AppTheme.text(
                                        12,
                                        color: AppTheme.navy,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${tr('Đề xuất bù', 'Proposed makeup')}: ${shortDate(DateTime.parse(d.request!.suggestedDate))}/${DateTime.parse(d.request!.suggestedDate).year} · ${tr('Ca', 'Period')} ${d.request!.suggestedShift}',
                                      style: AppTheme.text(
                                        12,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    profileAction(
                                      tr(
                                        'Cập nhật lịch bù',
                                        'Schedule makeup lesson',
                                      ),
                                      () async {
                                        await showTeachingLeaveForm(
                                          context,
                                          d,
                                          schedule: true,
                                        );
                                        if (mounted) await _load();
                                      },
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
    ),
  );
}

Future<void> showAdminTeachingLeaveInbox(
  BuildContext context, {
  String language = 'vi',
}) async {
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
      child: AdminTeachingLeavePage(
        onBack: () => Navigator.pop(ctx),
        language: language,
      ),
    ),
  );
}
