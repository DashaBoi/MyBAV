import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/app_theme.dart';

class AuthIcon extends StatelessWidget {
  final String name;
  final double size;

  const AuthIcon(this.name, {super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/auth/$name.svg',
      width: size,
      height: size,
    );
  }
}

class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 90,
        height: 90,
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Image.asset(
          'assets/auth/bav_logo.png',
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

class AuthHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const AuthHeading({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTheme.text(
            22,
            weight: FontWeight.w700,
            height: 28 / 22,
          ),
        ),
        const SizedBox(height: 7),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTheme.text(14),
          ),
        ),
      ],
    );
  }
}

class AuthPage extends StatelessWidget {
  final List<Widget> children;
  final String buttonLabel;
  final VoidCallback? onPressed;
  final bool loading;
  final Widget? bottom;
  final Color backgroundColor;

  const AuthPage({
    super.key,
    required this.children,
    required this.buttonLabel,
    required this.onPressed,
    this.loading = false,
    this.bottom,
    this.backgroundColor = AppTheme.navy,
  });

  @override
  Widget build(BuildContext context) {
    final keyboardOpen =
        MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: backgroundColor,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                keyboardOpen ? 12 : 28,
                16,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          physics: keyboardOpen
                              ? const ClampingScrollPhysics()
                              : const NeverScrollableScrollPhysics(),
                          keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.manual,
                          child: SizedBox(
                            width: constraints.maxWidth,
                            height: keyboardOpen
                                ? null
                                : constraints.maxHeight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.topCenter,
                              child: SizedBox(
                                width: constraints.maxWidth,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                  CrossAxisAlignment.stretch,
                                  children: children,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: loading ? null : onPressed,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.yellow,
                        foregroundColor: AppTheme.navy,
                        disabledBackgroundColor: AppTheme.yellow,
                        disabledForegroundColor: AppTheme.navy,
                        elevation: 0,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: loading
                          ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.navy,
                        ),
                      )
                          : Text(
                        buttonLabel,
                        style: AppTheme.text(
                          16,
                          color: AppTheme.navy,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 34,
                    child: Center(child: bottom),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthBackLink extends StatelessWidget {
  final VoidCallback? onPressed;

  const AuthBackLink({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 32),
        foregroundColor: Colors.white,
      ),
      child: Text(
        'Quay lại',
        style: AppTheme.text(14, weight: FontWeight.w600).copyWith(
          decoration: TextDecoration.underline,
          decorationColor: Colors.white,
        ),
      ),
    );
  }
}

class AuthField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final Widget trailing;
  final bool obscure;
  final bool enabled;
  final bool invalid;
  final bool highlighted;
  final TextInputType keyboardType;
  final ValueChanged<String>? onChanged;

  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.trailing,
    this.obscure = false,
    this.enabled = true,
    this.invalid = false,
    this.highlighted = false,
    this.keyboardType = TextInputType.text,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = invalid
        ? AppTheme.error
        : highlighted
        ? AppTheme.yellow
        : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.text(
            12,
            weight: FontWeight.w600,
            height: 15 / 12,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: 2),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  obscureText: obscure,
                  keyboardType: keyboardType,
                  autocorrect: false,
                  enableSuggestions: !obscure,
                  onChanged: onChanged,
                  style: AppTheme.text(
                    14,
                    color: AppTheme.navy,
                    weight: FontWeight.w400,
                  ),
                  cursorColor: AppTheme.navy,
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: AppTheme.text(
                      14,
                      color: AppTheme.hint,
                      weight: FontWeight.w400,
                    ),
                    isDense: true,
                    contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                ),
              ),
              SizedBox(
                width: 44,
                height: 44,
                child: Center(child: trailing),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthError extends StatelessWidget {
  final String message;
  final String? detail;
  final bool compact;

  const AuthError({
    super.key,
    required this.message,
    this.detail,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.all(compact ? 6 : 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(compact ? 8 : 12),
          border: compact
              ? null
              : Border.all(color: AppTheme.error, width: 2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AuthIcon(
              compact ? 'error_small' : 'warning',
              size: compact ? 14 : 22,
            ),
            SizedBox(width: compact ? 6 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: AppTheme.text(
                      compact ? 12 : 14,
                      color: AppTheme.error,
                      weight: FontWeight.w700,
                    ),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      detail!,
                      style: AppTheme.text(
                        12,
                        color: AppTheme.muted,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}