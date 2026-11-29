import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const navy = Color(0xFF0B0F6C);
  static const yellow = Color(0xFFF6A41F);
  static const pale = Color(0xFFE7E8F5);
  static const muted = Color(0xFF4A4E85);
  static const hint = Color(0xFF8A8DB3);
  static const error = Color(0xFFB3261E);

  static TextStyle text(
      double size, {
        Color color = Colors.white,
        FontWeight weight = FontWeight.w500,
        double height = 1.4,
      }) {
    return GoogleFonts.beVietnamPro(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
    );
  }

  static ThemeData get theme {
    final base = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.fromSeed(
        seedColor: navy,
        primary: navy,
        secondary: yellow,
      ),
    );

    return base.copyWith(
      textTheme: GoogleFonts.beVietnamProTextTheme(base.textTheme),
    );
  }
}