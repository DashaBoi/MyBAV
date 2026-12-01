import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';
import '../models/lecturer_models.dart';
import '../services/lecturer_api.dart';
import 'lecturer_ui.dart';

class LecturerDetailPage extends StatefulWidget {
  final String ownerUid, lecturerUid, language;
  final VoidCallback onBack;
  const LecturerDetailPage({
    super.key,
    required this.ownerUid,
    required this.lecturerUid,
    required this.language,
    required this.onBack,
  });
  @override
  State<LecturerDetailPage> createState() => _LecturerDetailPageState();
}

class _LecturerDetailPageState extends State<LecturerDetailPage> {
  LecturerDetail? _data;
  bool _loading = true, _failed = false;
  int _version = 0;
  String tr(String vi, String en) => lecturerText(widget.language, vi, en);
  String translated(String vi, String en) =>
      lecturerTranslated(widget.language, vi, en);
  String get unknown => tr('Chưa có thông tin', 'Not provided');
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LecturerDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerUid != widget.ownerUid ||
        oldWidget.lecturerUid != widget.lecturerUid) {
      _data = null;
      _load();
    }
  }

  Future<void> _load() async {
    final version = ++_version;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await LecturerApi(widget.ownerUid)
          .detail(widget.lecturerUid);
      if (mounted && version == _version)
        setState(() {
          _data = data;
          _loading = false;
        });
    } catch (_) {
      if (mounted && version == _version)
        setState(() {
          _loading = false;
          _failed = true;
        });
    }
  }

  Future<void> _open(Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication))
        throw StateError('No application');
    } catch (_) {
      if (mounted)
        profileNotice(
          context,
          tr(
            'Không thể mở liên kết. Bạn có thể sao chép để mở thủ công.',
            'Could not open the link. You can copy it and open it manually.',
          ),
        );
    }
  }

  Future<void> _copy(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (mounted) profileNotice(context, tr('Đã sao chép.', 'Copied.'));
    } catch (_) {
      if (mounted)
        profileNotice(
          context,
          tr(
            'Không thể sao chép. Vui lòng thử lại.',
            'Could not copy. Please try again.',
          ),
        );
    }
  }

  Widget _heading(String icon, String title) => Container(
    padding: const EdgeInsets.only(bottom: 8),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppTheme.pale)),
    ),
    child: Row(
      children: [
        lecturerIcon(icon),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: AppTheme.text(
              14,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _card(List<Widget> children) => profileCard([
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  ]);
  Widget _field(
    String title,
    String value, {
    bool last = false,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) => Material(
    color: Colors.white,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: AppTheme.pale)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTheme.text(
                12,
                color: AppTheme.muted,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value.isEmpty ? unknown : value,
              style: AppTheme.text(
                13,
                color: AppTheme.navy,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
  String date(DateTime value) {
    final d = value.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Widget _profile(LecturerCard p) => profileCard([
    Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              LecturerPortrait(lecturer: p, width: 96, height: 96, radius: 20),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.fullName,
                      style: AppTheme.text(
                        18,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lecturerPosition(widget.language, p).isEmpty
                          ? tr('Giảng viên', 'Lecturer')
                          : lecturerPosition(widget.language, p),
                      style: AppTheme.text(13, color: AppTheme.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (p.updatedAt != null) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppTheme.pale),
            const SizedBox(height: 10),
            Text(
              '${tr('Cập nhật ngày', 'Updated')}: ${date(p.updatedAt!)}',
              style: AppTheme.text(
                11,
                color: const Color(0xFFB3261E),
                weight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    ),
  ]);
  Widget _information(LecturerDetail d) => _card([
    _heading('information', tr('Thông tin thầy/cô', 'Lecturer information')),
    _field(
      tr('Bộ môn / Đơn vị', 'Department'),
      lecturerDepartment(widget.language, d.profile),
    ),
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Phụ trách học phần', 'Teaching responsibilities'),
            style: AppTheme.text(
              12,
              color: AppTheme.muted,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          if (d.courses.isEmpty)
            Text(
              tr(
                'Chưa có học phần được phân công.',
                'No courses assigned yet.',
              ),
              style: AppTheme.text(13, color: AppTheme.navy),
            ),
          for (final course in d.courses)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: const BoxDecoration(
                      color: AppTheme.yellow,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          translated(course.name, course.nameEn),
                          style: AppTheme.text(
                            13,
                            color: AppTheme.navy,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${course.courseCode} · ${course.credits} ${tr('TC', 'cr')}',
                          style: AppTheme.text(11, color: AppTheme.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    const Divider(height: 1, color: AppTheme.pale),
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Chia sẻ nghiên cứu', 'Research profile'),
            style: AppTheme.text(
              12,
              color: AppTheme.muted,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          d.researchUrl.isEmpty
              ? Text(unknown, style: AppTheme.text(13, color: AppTheme.navy))
              : InkWell(
                  onTap: () => _open(Uri.parse(d.researchUrl)),
                  onLongPress: () => _copy(d.researchUrl),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            d.researchUrl.replaceFirst('https://', ''),
                            style: AppTheme.text(
                              13,
                              color: AppTheme.navy,
                              weight: FontWeight.w700,
                            ).copyWith(decoration: TextDecoration.underline),
                          ),
                        ),
                        const SizedBox(width: 6),
                        lecturerIcon('external', size: 14),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    ),
    if (d.academicTitle.isNotEmpty)
      _field(
        tr('Học hàm', 'Academic title'),
        translated(d.academicTitle, d.academicTitleEn),
      ),
    if (d.bio.isNotEmpty)
      _field(tr('Giới thiệu', 'About'), translated(d.bio, d.bioEn), last: true),
  ]);
  Widget _contact(LecturerDetail d) => _card([
    _heading('phone', tr('Liên hệ', 'Contact')),
    _field(
      tr('Số điện thoại', 'Phone'),
      d.publicPhoneNumber,
      onTap: d.publicPhoneNumber.isEmpty
          ? null
          : () => _open(
              Uri(
                scheme: 'tel',
                path: d.publicPhoneNumber.replaceAll(RegExp(r'[^+0-9]'), ''),
              ),
            ),
      onLongPress: d.publicPhoneNumber.isEmpty
          ? null
          : () => _copy(d.publicPhoneNumber),
    ),
    _field(
      'Email',
      d.publicEmail,
      onTap: d.publicEmail.isEmpty
          ? null
          : () => _open(Uri(scheme: 'mailto', path: d.publicEmail)),
      onLongPress: d.publicEmail.isEmpty ? null : () => _copy(d.publicEmail),
    ),
    _field(
      tr('Văn phòng', 'Office'),
      translated(d.office, d.officeEn),
      last: true,
    ),
  ]);
  Widget _qualification(LecturerDetail d) {
    final specialties =
        widget.language == 'en' && d.specializationsEn.isNotEmpty
        ? d.specializationsEn
        : d.specializations;
    return _card([
      _heading('qualification', tr('Chuyên môn', 'Qualifications')),
      if (d.qualifications.isEmpty && specialties.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(unknown, style: AppTheme.text(13, color: AppTheme.navy)),
        ),
      for (int i = 0; i < d.qualifications.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (d.qualifications[i].abbreviation.isNotEmpty) ...[
                Container(
                  width: 44,
                  constraints: const BoxConstraints(minHeight: 28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 5,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == 0 ? AppTheme.navy : AppTheme.pale,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    translated(
                      d.qualifications[i].abbreviation,
                      d.qualifications[i].abbreviationEn,
                    ),
                    textAlign: TextAlign.center,
                    style: AppTheme.text(
                      12,
                      color: i == 0 ? Colors.white : AppTheme.navy,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      translated(
                        d.qualifications[i].degree,
                        d.qualifications[i].degreeEn,
                      ),
                      style: AppTheme.text(
                        13,
                        color: AppTheme.navy,
                        weight: FontWeight.w700,
                      ),
                    ),
                    if (d.qualifications[i].field.isNotEmpty)
                      Text(
                        translated(
                          d.qualifications[i].field,
                          d.qualifications[i].fieldEn,
                        ),
                        style: AppTheme.text(12, color: AppTheme.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (specialties.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final text in specialties)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.pale,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  text,
                  style: AppTheme.text(
                    12,
                    color: AppTheme.navy,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Column(
      children: [
        ProfileHeader(
          tr('Thông tin giảng viên', 'Lecturer profile'),
          onBack: widget.onBack,
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _failed || data == null
              ? lecturerFailure(widget.language, _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    children: [
                      _profile(data.profile),
                      const SizedBox(height: 16),
                      _information(data),
                      const SizedBox(height: 8),
                      _contact(data),
                      const SizedBox(height: 8),
                      _qualification(data),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
