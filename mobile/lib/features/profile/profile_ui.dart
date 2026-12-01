import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mybav/app/app_theme.dart';

const profileBackground = Color(0xFFF4F5FB);
Widget profileIcon(String name, double size, {double? height}) => SizedBox(width: size, height: height ?? size,
  child: SvgPicture.asset('assets/icons/profile/$name.svg', fit: BoxFit.contain));

class ProfileHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  const ProfileHeader(this.title, {super.key, this.onBack});
  @override
  Widget build(BuildContext context) => Container(height: 72, color: AppTheme.navy,
    padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [
      IconButton(onPressed: onBack, icon: profileIcon('back', 22)),
      const SizedBox(width: 4),
      Expanded(child: Text(title, style: AppTheme.text(18, weight: FontWeight.w700))),
    ]));
}

Widget profileCard(List<Widget> children) => Container(
  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
    boxShadow: [BoxShadow(color: AppTheme.navy.withValues(alpha: .08), blurRadius: 4, offset: const Offset(0, 1))]),
  clipBehavior: Clip.antiAlias,
  child: Column(mainAxisSize: MainAxisSize.min, children: children));

Widget profileAction(String label, VoidCallback? onTap, {bool outlined = false}) => SizedBox(
  width: double.infinity, height: 48,
  child: outlined ? OutlinedButton(onPressed: onTap,
    style: OutlinedButton.styleFrom(foregroundColor: AppTheme.navy,
      side: const BorderSide(color: AppTheme.navy), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    child: Text(label, maxLines: 1, style: AppTheme.text(14, color: AppTheme.navy, weight: FontWeight.w700)))
  : FilledButton(onPressed: onTap,
    style: FilledButton.styleFrom(backgroundColor: AppTheme.yellow, foregroundColor: AppTheme.navy,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1,
      style: AppTheme.text(16, color: AppTheme.navy, weight: FontWeight.w700)))));

void profileNotice(BuildContext context, String message) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => Positioned(top: 0, left: 12, right: 12,
    child: SafeArea(bottom: false, child: TweenAnimationBuilder<Offset>(
      tween: Tween(begin: const Offset(0, -1.5), end: Offset.zero),
      duration: const Duration(milliseconds: 220),
      builder: (_, offset, child) => FractionalTranslation(translation: offset, child: child),
      child: Material(color: AppTheme.navy, elevation: 8, borderRadius: BorderRadius.circular(12),
        child: Container(height: 50, alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(message,
            maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.text(12, weight: FontWeight.w600))),
      ),
    ))));
  overlay.insert(entry);
  Timer(const Duration(seconds: 4), () { entry.remove(); entry.dispose(); });
}

String profileText(String language, String vi, String en) => language == 'en' ? en : vi;
