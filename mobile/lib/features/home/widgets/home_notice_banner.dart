import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/app_theme.dart';

class HomeNoticeBanner extends StatelessWidget {
  const HomeNoticeBanner({
    super.key,
    required this.text,
    this.onTap,
  });

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.yellow,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          child: Row(
            children: [
              SvgPicture.asset(
                'assets/home/bell_small.svg',
                width: 12.47,
                height: 18.0017,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: AppTheme.text(
                    13,
                    color: AppTheme.navy,
                    weight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SvgPicture.asset(
                'assets/home/chevron.svg',
                width: 11.09,
                height: 15.9945,
              ),
            ],
          ),
        ),
      ),
    );
  }
}