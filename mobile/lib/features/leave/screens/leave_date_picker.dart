import 'package:material_ui/material_ui.dart';
import 'package:mybav/app/app_theme.dart';

import '../../profile/profile_ui.dart';

Future<DateTime?> pickLeaveDate(
  BuildContext context,
  DateTime initial,
  String language,
) {
  String tr(String vi, String en) => profileText(language, vi, en);
  final local = DateTime.now().toUtc().add(const Duration(hours: 7));
  final today = DateTime(local.year, local.month, local.day);
  var selected = initial.isBefore(today) ? today : initial;
  var month = DateTime(selected.year, selected.month);
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .9,
    ),
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final days = DateUtils.getDaysInMonth(month.year, month.month);
        final offset = month.weekday - 1;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => update(
                          () => month = DateTime(month.year, month.month - 1),
                        ),
                        icon: const Icon(
                          Icons.chevron_left,
                          color: AppTheme.navy,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${tr('Tháng', 'Month')} ${month.month}/${month.year}',
                          textAlign: TextAlign.center,
                          style: AppTheme.text(
                            16,
                            color: AppTheme.navy,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => update(
                          () => month = DateTime(month.year, month.month + 1),
                        ),
                        icon: const Icon(
                          Icons.chevron_right,
                          color: AppTheme.navy,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      for (final label
                          in language == 'en'
                              ? ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                              : ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'])
                        Expanded(
                          child: Center(
                            child: Text(
                              label,
                              style: AppTheme.text(11, color: AppTheme.muted),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                          mainAxisExtent: 36,
                        ),
                    itemCount: ((offset + days + 6) ~/ 7) * 7,
                    itemBuilder: (_, i) {
                      final day = i - offset + 1;
                      if (day < 1 || day > days) return const SizedBox.shrink();
                      final date = DateTime(month.year, month.month, day);
                      final enabled = !date.isBefore(today);
                      final active = DateUtils.isSameDay(date, selected);
                      return Material(
                        color: active
                            ? AppTheme.yellow
                            : enabled
                            ? AppTheme.pale
                            : const Color(0xFFF4F4F6),
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          onTap: enabled
                              ? () => update(() => selected = date)
                              : null,
                          borderRadius: BorderRadius.circular(8),
                          child: Center(
                            child: Text(
                              '$day',
                              style: AppTheme.text(
                                12,
                                color: enabled ? AppTheme.navy : AppTheme.muted,
                                weight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  profileAction(
                    tr('Chọn', 'Select'),
                    () => Navigator.pop(ctx, selected),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<int?> pickLeaveShift(
  BuildContext context,
  int initial,
  String language,
) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  constraints: BoxConstraints(
    maxHeight: MediaQuery.sizeOf(context).height * .9,
  ),
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (ctx) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              profileText(language, 'Ca học bù', 'Makeup period'),
              style: AppTheme.text(
                18,
                color: AppTheme.navy,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            for (int shift = 1; shift <= 4; shift++) ...[
              profileAction(
                '${profileText(language, 'Ca', 'Period')} $shift',
                () => Navigator.pop(ctx, shift),
                outlined: shift != initial,
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    ),
  ),
);
