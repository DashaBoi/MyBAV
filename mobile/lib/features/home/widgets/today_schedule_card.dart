import 'package:mybav/core/localization/app_language.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';

class ScheduleSlot {
  const ScheduleSlot({required this.label, this.title, this.subtitle});

  final String label;
  final String? title;
  final String? subtitle;

  bool get isEmpty => title == null;
}

class TodayScheduleCard extends StatelessWidget {
  const TodayScheduleCard({
    super.key,
    required this.title,
    required this.slots,
    this.labelWidth = 44,
  });

  final String title;
  final List<ScheduleSlot> slots;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTheme.text(
              16,
              color: AppTheme.navy,
              weight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          SizedBox(height: 8),
          for (var index = 0; index < slots.length; index++) ...[
            if (index > 0) const SizedBox(height: 8),
            _buildSlot(slots[index]),
          ],
        ],
      ),
    );
  }

  Widget _buildSlot(ScheduleSlot slot) {
    final muted = Color(0xFF5A5E8C);

    return Container(
      constraints: BoxConstraints(minHeight: slot.isEmpty ? 44 : 52),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: slot.isEmpty ? const Color(0xFFEEF0F8) : AppTheme.navy,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                slot.label,
                maxLines: 1,
                softWrap: false,
                style: AppTheme.text(
                  12,
                  color: slot.isEmpty ? muted : AppTheme.yellow,
                  weight: slot.isEmpty ? FontWeight.w600 : FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: slot.isEmpty
                ? Text(
                    AppLanguage.tr('Trống', 'Free'),
                    style: AppTheme.text(
                      12,
                      color: muted,
                      weight: FontWeight.w400,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        slot.title!,
                        style: AppTheme.text(
                          12,
                          weight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if (slot.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          slot.subtitle!,
                          style: AppTheme.text(
                            11,
                            color: const Color(0xFFDADBF0),
                            weight: FontWeight.w400,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
