import 'package:mybav/core/localization/app_language.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/app_theme.dart';

class HomeHeader extends StatefulWidget {
  const HomeHeader({super.key, required this.fullName, this.onSearch});

  final String fullName;
  final VoidCallback? onSearch;

  @override
  State<HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<HomeHeader> {
  late final Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();

    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String get _initials {
    final words = widget.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) return '?';

    final selected = words.length > 1 ? words.sublist(words.length - 2) : words;

    return selected.map((word) => word.characters.first).join().toUpperCase();
  }

  String get _dateLabel {
    final weekdays = [
      AppLanguage.tr('Thứ Hai', 'Monday'),
      AppLanguage.tr('Thứ Ba', 'Tuesday'),
      AppLanguage.tr('Thứ Tư', 'Wednesday'),
      AppLanguage.tr('Thứ Năm', 'Thursday'),
      AppLanguage.tr('Thứ Sáu', 'Friday'),
      AppLanguage.tr('Thứ Bảy', 'Saturday'),
      AppLanguage.tr('Chủ Nhật', 'Sunday'),
    ];

    String two(int value) => value.toString().padLeft(2, '0');

    return '${weekdays[_now.weekday - 1]}, '
        '${two(_now.day)}/${two(_now.month)}/${_now.year}'
        ' · ${two(_now.hour)}:${two(_now.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppTheme.navy,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                child: Image.asset('assets/home/logo.png', fit: BoxFit.contain),
              ),
              IconButton(
                tooltip: AppLanguage.tr('Tìm kiếm', 'Search'),
                onPressed: widget.onSearch,
                icon: SvgPicture.asset(
                  'assets/home/search.svg',
                  width: 22,
                  height: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  _initials,
                  style: AppTheme.text(
                    20,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLanguage.tr('Xin chào,', 'Hello,'),
                      style: AppTheme.text(
                        14,
                        weight: FontWeight.w400,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.text(
                        18,
                        weight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _dateLabel,
                      style: AppTheme.text(
                        12,
                        color: const Color(0xFFDADBF0),
                        weight: FontWeight.w400,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
