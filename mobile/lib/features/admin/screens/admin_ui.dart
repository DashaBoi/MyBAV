import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../services/admin_api.dart';

Widget adminHeader(
  String title, {
  VoidCallback? onBack,
  List<Widget> actions = const [],
}) => Container(
  color: AppTheme.navy,
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
  child: Row(
    children: [
      if (onBack != null)
        IconButton(
          onPressed: onBack,
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.white,
            size: 20,
          ),
        ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(title, style: AppTheme.text(18, weight: FontWeight.w700)),
        ),
      ),
      ...actions,
    ],
  ),
);
Widget adminFailure(Object error, String language, VoidCallback retry) =>
    Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              adminError(error, language),
              textAlign: TextAlign.center,
              style: AppTheme.text(14, color: AppTheme.navy),
            ),
            TextButton(
              onPressed: retry,
              child: Text(profileText(language, 'Thử lại', 'Retry')),
            ),
          ],
        ),
      ),
    );
Widget adminSearch(TextEditingController controller, String hint) => TextField(
  controller: controller,
  style: AppTheme.text(13, color: AppTheme.navy),
  decoration: InputDecoration(
    hintText: hint,
    hintStyle: AppTheme.text(12, color: AppTheme.hint),
    prefixIcon: const Icon(Icons.search, color: AppTheme.navy),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
  ),
);
Widget adminSelect(
  String value,
  List<(String, String)> options,
  ValueChanged<String>? onChanged,
) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 12),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
  ),
  child: DropdownButtonHideUnderline(
    child: DropdownButton<String>(
      value: options.any((e) => e.$1 == value) ? value : null,
      isExpanded: true,
      style: AppTheme.text(12, color: AppTheme.navy, weight: FontWeight.w600),
      items: [
        for (final item in options)
          DropdownMenuItem(
            value: item.$1,
            child: Text(item.$2, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged == null
          ? null
          : (v) {
              if (v != null) onChanged(v);
            },
    ),
  ),
);
String adminStatus(String status, String language) => profileText(
  language,
  switch (status) {
    'official' => 'Chính thức',
    'trial' => 'Học thử',
    'pending_allocation' => 'Chờ xếp lớp',
    'cancelled' => 'Đã hủy',
    'completed' => 'Đã kết thúc',
    'open' => 'Đang mở',
    'closed' => 'Đã đóng đăng ký',
    'draft' => 'Bản nháp',
    _ => status,
  },
  switch (status) {
    'official' => 'Official',
    'trial' => 'Trial',
    'pending_allocation' => 'Awaiting allocation',
    'cancelled' => 'Cancelled',
    'completed' => 'Completed',
    'open' => 'Open',
    'closed' => 'Registration closed',
    'draft' => 'Draft',
    _ => status,
  },
);
