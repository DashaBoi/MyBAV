import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';
import '../../profile/profile_ui.dart';
import '../models/swap_models.dart';

Widget swapAsset(String name) {
  const dimensions = <String, (double, double)>{
    'back': (22, 22),
    'back_form': (22, 22),
    'search': (22, 22),
    'exchange': (16, 16),
    'exchange_detail': (16, 16),
    'check': (20, 20),
    'chevron': (12, 7),
    'info': (15.5, 15.5),
    'radio': (22, 22),
    'lock': (9, 10),
  };
  final size = dimensions[name]!;
  return SizedBox(
    width: size.$1,
    height: size.$2,
    child: SvgPicture.asset('assets/icons/swap/$name.svg'),
  );
}

Widget swapHeader(String title, VoidCallback? onBack, {bool form = false}) =>
    Container(
      height: 72,
      color: AppTheme.navy,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              onPressed: onBack,
              icon: swapAsset(form ? 'back_form' : 'back'),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              style: AppTheme.text(18, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
Widget swapButton(
  String label,
  VoidCallback? action, {
  bool outlined = false,
  bool compact = false,
  bool checked = false,
}) => SizedBox(
  height: compact
      ? 40
      : outlined
      ? 44
      : 48,
  child: outlined
      ? OutlinedButton(
          onPressed: action,
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppTheme.navy, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.text(
              compact ? 12 : 14,
              color: AppTheme.navy,
              weight: FontWeight.w700,
            ),
          ),
        )
      : FilledButton(
          onPressed: action,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.yellow,
            disabledBackgroundColor: const Color(0xFFDCDCE2),
            foregroundColor: AppTheme.navy,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (checked) ...[swapAsset('check'), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.text(
                    compact ? 12 : 16,
                    color: action == null
                        ? const Color(0xFF757587)
                        : AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
);
String swapSchedule(
  SwapSection? section,
  String language, {
  String separator = ' - ',
}) {
  if (section == null || section.schedule.isEmpty) return '—';
  return section.schedule
      .map(
        (slot) =>
            '${language == 'en'
                ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][slot.weekday - 1]
                : slot.weekday == 7
                ? 'CN'
                : 'Thứ ${slot.weekday + 1}'} · ${profileText(language, 'Ca', 'Period')} ${slot.shift}',
      )
      .join(separator);
}

Widget swapClassBox(
  SwapSection? section,
  String language, {
  required bool dark,
  required String label,
  bool detailed = false,
}) {
  final textColor = dark ? Colors.white : AppTheme.navy,
      muted = dark ? AppTheme.pale : AppTheme.muted;
  return Container(
    constraints: BoxConstraints(minHeight: detailed ? 145 : 44),
    padding: EdgeInsets.all(detailed ? 12 : 10),
    decoration: BoxDecoration(
      color: dark ? AppTheme.navy : AppTheme.pale,
      borderRadius: BorderRadius.circular(detailed ? 16 : 12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (detailed) ...[
          Text(
            label,
            style: AppTheme.text(10, color: muted, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          section?.code ?? '—',
          style: AppTheme.text(
            detailed ? 15 : 12,
            color: textColor,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          swapSchedule(section, language, separator: detailed ? '\n' : ' - '),
          maxLines: detailed ? null : 2,
          overflow: detailed ? null : TextOverflow.ellipsis,
          style: AppTheme.text(
            detailed ? 11 : 8,
            color: textColor,
            height: 1.4,
          ),
        ),
        if (detailed) ...[
          const SizedBox(height: 4),
          Divider(
            height: 1,
            color: dark
                ? Colors.white.withValues(alpha: .2)
                : AppTheme.navy.withValues(alpha: .2),
          ),
          const SizedBox(height: 4),
          Text(
            profileText(language, 'Giảng viên', 'Lecturer'),
            style: AppTheme.text(10, color: muted),
          ),
          const SizedBox(height: 2),
          Text(
            section?.lecturerName ?? '—',
            style: AppTheme.text(12, color: textColor, weight: FontWeight.w700),
          ),
        ],
      ],
    ),
  );
}

Widget swapPair(
  SwapSection? from,
  SwapSection? to,
  String language, {
  bool detailed = false,
  bool completed = false,
}) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!detailed) ...[
              Text(
                profileText(
                  language,
                  completed ? 'Lớp trước đổi' : 'Đang học',
                  completed ? 'Previous class' : 'Current class',
                ),
                style: AppTheme.text(10, color: AppTheme.muted),
              ),
              const SizedBox(height: 4),
            ],
            Expanded(
              child: swapClassBox(
                from,
                language,
                dark: true,
                label: profileText(language, 'LỚP CỦA BẠN', 'YOUR CLASS'),
                detailed: detailed,
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: detailed ? 4 : 6),
        child: Center(
          child: detailed
              ? Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppTheme.yellow,
                    shape: BoxShape.circle,
                  ),
                  child: swapAsset('exchange_detail'),
                )
              : swapAsset('exchange'),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!detailed) ...[
              Text(
                profileText(
                  language,
                  completed ? 'Lớp đã nhận' : 'Muốn đổi sang',
                  completed ? 'New class' : 'Desired class',
                ),
                style: AppTheme.text(10, color: AppTheme.muted),
              ),
              const SizedBox(height: 4),
            ],
            Expanded(
              child: swapClassBox(
                to,
                language,
                dark: false,
                label: profileText(
                  language,
                  'LỚP BẠN SẼ NHẬN',
                  'INCOMING CLASS',
                ),
                detailed: detailed,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);
Widget swapHandle() => Center(
  child: Container(
    width: 40,
    height: 4,
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFDCDCE2),
      borderRadius: BorderRadius.circular(2),
    ),
  ),
);
String swapState(String state, String language) => profileText(
  language,
  switch (state) {
    'open' => 'Đang hiển thị',
    'pending' => 'Chờ xác nhận',
    'completed' => 'Đã hoàn thành',
    'declined' => 'Đã từ chối',
    'cancelled' => 'Đã hủy',
    'expired' => 'Đã hết hạn',
    'invalidated' => 'Điều kiện thay đổi',
    _ => state,
  },
  switch (state) {
    'open' => 'Open',
    'pending' => 'Awaiting confirmation',
    'completed' => 'Completed',
    'declined' => 'Declined',
    'cancelled' => 'Cancelled',
    'expired' => 'Expired',
    'invalidated' => 'No longer eligible',
    _ => state,
  },
);
String swapDeadline(DateTime value) {
  final date = value.toUtc().add(const Duration(hours: 7));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year} ${two(date.hour)}:${two(date.minute)}';
}
