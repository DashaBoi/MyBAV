import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../../schedule/models/calendar_models.dart' show dateKey, shortDate;
import '../models/teaching_leave_models.dart';
import '../services/teaching_leave_api.dart';
import 'leave_date_picker.dart';

Future<void> showTeachingLeaveForm(
  BuildContext context,
  TeachingLeaveDetail detail, {
  bool schedule = false,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  isDismissible: false,
  enableDrag: false,
  backgroundColor: profileBackground,
  barrierColor: AppTheme.navy.withValues(alpha: .6),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (ctx) => SizedBox(
    height: MediaQuery.sizeOf(ctx).height * .92,
    child: _TeachingLeaveForm(detail: detail, schedule: schedule),
  ),
);

class _TeachingLeaveForm extends StatefulWidget {
  final TeachingLeaveDetail detail;
  final bool schedule;
  const _TeachingLeaveForm({required this.detail, required this.schedule});
  @override
  State<_TeachingLeaveForm> createState() => _TeachingLeaveFormState();
}

class _TeachingLeaveFormState extends State<_TeachingLeaveForm> {
  final _api = TeachingLeaveApi();
  final _room = TextEditingController();
  TeachingLeaveDetail? _saved;
  late DateTime _date;
  late int _shift;
  String _reasonCode = 'busy', _mode = 'offline';
  bool _busy = false;
  String? _error;
  TeachingLeaveDetail get d => _saved ?? widget.detail;
  String get language => d.language;
  String tr(String vi, String en) => profileText(language, vi, en);
  bool get _readonly =>
      _saved != null || (!widget.schedule && d.request != null);
  @override
  void initState() {
    super.initState();
    final request = d.request;
    _date = DateTime.parse(
      request?.suggestedDate.isNotEmpty == true
          ? request!.suggestedDate
          : d.original.date,
    );
    _shift = request?.suggestedShift ?? d.original.shift;
    _reasonCode =
        request != null && ['busy', 'sick'].contains(request.reasonCode)
        ? request!.reasonCode
        : 'busy';
    _room.text = d.original.room;
    _mode = d.original.deliveryMode == 'online' ? 'online' : 'offline';
  }

  @override
  void dispose() {
    _room.dispose();
    super.dispose();
  }

  String reasonLabel(String code) => switch (code) {
    'sick' => tr('Nghỉ ốm', 'Illness'),
    'busy' => tr('Bận việc', 'Personal commitments'),
    _ => '—',
  };
  String slotLabel(LeaveSlot slot) =>
      '${shortDate(DateTime.parse(slot.date))}/${DateTime.parse(slot.date).year} · ${tr('Ca', 'Period')} ${slot.shift}';
  Widget _card(String label, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: profileCard([
      SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                textAlign: TextAlign.left,
                style: AppTheme.text(
                  11,
                  color: AppTheme.muted,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                text,
                textAlign: TextAlign.left,
                style: AppTheme.text(
                  14,
                  color: AppTheme.navy,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ]),
  );
  Widget _picker(String label, String value, VoidCallback action) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.text(
            12,
            color: AppTheme.muted,
            weight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: _busy ? null : action,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: AppTheme.text(
                        13,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more, color: AppTheme.navy, size: 20),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
  Future<void> _submit() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (widget.schedule && _mode == 'offline' && _room.text.trim().isEmpty) {
      setState(
        () => _error = tr(
          'Hãy nhập phòng học bù.',
          'Enter the makeup classroom.',
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(
          tr('Xác nhận thông tin', 'Confirm details'),
          style: AppTheme.text(
            18,
            color: AppTheme.navy,
            weight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Quay lại', 'Back')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Xác nhận', 'Confirm')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = widget.schedule
          ? await _api.schedule(
              d.lessonId,
              date: dateKey(_date),
              shift: _shift,
              room: _room.text.trim(),
              mode: _mode,
            )
          : await _api.report(
              d.lessonId,
              reasonCode: _reasonCode,
              reasonDetail: '',
              date: dateKey(_date),
              shift: _shift,
            );
      if (!mounted) return;
      setState(() => _saved = result);
      profileNotice(
        context,
        widget.schedule
            ? tr('Đã cập nhật lịch học bù.', 'Makeup lesson scheduled.')
            : tr('Đã gửi báo nghỉ giảng dạy.', 'Teaching absence reported.'),
      );
    } catch (e) {
      if (mounted) setState(() => _error = teachingLeaveError(e, language));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = d.request;
    final makeup = request?.makeup;
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              color: AppTheme.navy,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      widget.schedule
                          ? tr('Cập nhật lịch bù', 'Schedule makeup lesson')
                          : _readonly
                          ? tr('Báo nghỉ giảng dạy', 'Teaching absence report')
                          : tr('Xin nghỉ dạy', 'Report teaching absence'),
                      style: AppTheme.text(16, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  20 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_readonly && request != null) ...[
                      _card(
                        tr('Trạng thái', 'Status'),
                        request.status == 'scheduled'
                            ? tr(
                                'Đã cập nhật lịch bù',
                                'Makeup lesson scheduled',
                              )
                            : tr(
                                'Đang chờ cập nhật lịch bù',
                                'Awaiting makeup schedule',
                              ),
                      ),
                      _card(
                        tr('Thời gian gửi', 'Submitted'),
                        _submitted(request.submittedAt),
                      ),
                    ],
                    _card(
                      tr('Môn / Lớp học phần', 'Course / Class'),
                      '${d.courseName} · ${d.sectionCode}',
                    ),
                    _card(
                      tr('Buổi nghỉ', 'Cancelled lesson'),
                      slotLabel(d.original),
                    ),
                    if (_readonly || widget.schedule) ...[
                      _card(
                        tr('Lý do nghỉ', 'Absence reason'),
                        reasonLabel(request?.reasonCode ?? _reasonCode),
                      ),
                      if (request?.suggestedDate.isNotEmpty == true)
                        _card(
                          tr('Lịch học bù dự kiến', 'Proposed makeup schedule'),
                          '${shortDate(DateTime.parse(request!.suggestedDate))}/${DateTime.parse(request.suggestedDate).year} · ${tr('Ca', 'Period')} ${request.suggestedShift}',
                        ),
                    ] else ...[
                      Text(
                        tr('Lý do xin nghỉ', 'Absence reason'),
                        style: AppTheme.text(
                          12,
                          color: AppTheme.muted,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _reasonCode,
                            isExpanded: true,
                            items: [
                              for (final code in ['busy', 'sick'])
                                DropdownMenuItem(
                                  value: code,
                                  child: Text(
                                    reasonLabel(code),
                                    style: AppTheme.text(
                                      14,
                                      color: AppTheme.navy,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                            onChanged: _busy
                                ? null
                                : (v) => setState(() => _reasonCode = v!),
                          ),
                        ),
                      ),
                    ],
                    if (!_readonly) ...[
                      const SizedBox(height: 12),
                      Text(
                        widget.schedule
                            ? tr(
                                'Lịch học bù chính thức',
                                'Confirmed makeup schedule',
                              )
                            : tr(
                                'Lịch học bù dự kiến',
                                'Proposed makeup schedule',
                              ),
                        style: AppTheme.text(
                          14,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _picker(
                            tr('Ngày / tháng', 'Date'),
                            '${shortDate(_date)}/${_date.year}',
                            () async {
                              final date = await pickLeaveDate(
                                context,
                                _date,
                                language,
                              );
                              if (mounted && date != null)
                                setState(() => _date = date);
                            },
                          ),
                          const SizedBox(width: 12),
                          _picker(
                            tr('Ca học', 'Period'),
                            '${tr('Ca', 'Period')} $_shift',
                            () async {
                              final shift = await pickLeaveShift(
                                context,
                                _shift,
                                language,
                              );
                              if (mounted && shift != null)
                                setState(() => _shift = shift);
                            },
                          ),
                        ],
                      ),
                      if (widget.schedule) ...[
                        const SizedBox(height: 12),
                        DropdownButton<String>(
                          value: _mode,
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(
                              value: 'offline',
                              child: Text(tr('Tại lớp', 'In person')),
                            ),
                            DropdownMenuItem(
                              value: 'online',
                              child: Text(tr('Trực tuyến', 'Online')),
                            ),
                          ],
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _mode = v!),
                        ),
                        if (_mode == 'offline')
                          TextField(
                            controller: _room,
                            enabled: !_busy,
                            maxLength: 80,
                            style: AppTheme.text(14, color: AppTheme.navy),
                            decoration: InputDecoration(
                              labelText: tr('Phòng học bù', 'Makeup classroom'),
                            ),
                          ),
                      ] else ...[
                        const SizedBox(height: 12),
                        Text(
                          tr(
                            'Đây chỉ là lịch dự kiến. Lịch chính thức sẽ được thông báo sau',
                            'This is a just proposal. Official date will be inform to you later',
                          ),
                          style: AppTheme.text(12, color: AppTheme.muted),
                        ),
                      ],
                    ],
                    if (_readonly && makeup != null)
                      _card(
                        tr(
                          'Lịch học bù chính thức',
                          'Confirmed makeup schedule',
                        ),
                        '${slotLabel(makeup)}\n${makeup.room}',
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          _error!,
                          style: AppTheme.text(
                            13,
                            color: const Color(0xFFB3261E),
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    if (_busy)
                      const Center(child: CircularProgressIndicator())
                    else if (_readonly)
                      profileAction(
                        tr('Quay về lịch giảng dạy', 'Back to timetable'),
                        () => Navigator.pop(context),
                        outlined: true,
                      )
                    else
                      profileAction(
                        widget.schedule
                            ? tr('Lưu lịch học bù', 'Save makeup schedule')
                            : tr('Gửi báo nghỉ', 'Submit absence report'),
                        _submit,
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

  String _submitted(String raw) {
    final date = DateTime.tryParse(raw)?.toUtc().add(const Duration(hours: 7));
    if (date == null) return '—';
    return '${shortDate(date)}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
