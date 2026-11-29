import 'package:material_ui/material_ui.dart';

import '../../../app/app_theme.dart';
import '../models/app_user.dart';
import '../widgets/auth_widgets.dart';
import 'login_page.dart';

class RoleSelectionPage extends StatefulWidget {
  final ValueChanged<AppUser> onAuthenticated;

  const RoleSelectionPage({
    super.key,
    required this.onAuthenticated,
  });

  @override
  State<RoleSelectionPage> createState() => _RoleSelectionPageState();
}

class _RoleSelectionPageState extends State<RoleSelectionPage> {
  String _group = 'student';

  Widget _roleCard({
    required String group,
    required String title,
    required String icon,
  }) {
    final selected = _group == group;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => setState(() => _group = group),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                width: 2,
                color: selected ? AppTheme.yellow : Colors.white,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppTheme.pale,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: AuthIcon(icon, size: 30),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: AppTheme.text(
                      16,
                      color: Colors.black,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? AppTheme.yellow : null,
                    border: selected
                        ? null
                        : Border.all(
                      color: const Color(0xFFDCDCE2),
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Center(
                    child: AuthIcon('selected', size: 14),
                  )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      buttonLabel: 'Tiếp tục',
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LoginPage(
              roleGroup: _group,
              onAuthenticated: widget.onAuthenticated,
            ),
          ),
        );
      },
      children: [
        const AuthLogo(),
        const SizedBox(height: 10),
        const AuthHeading(
          title: 'Chọn vai trò',
          subtitle: 'Bạn sử dụng ứng dụng với tư cách nào?',
        ),
        const SizedBox(height: 32),
        _roleCard(
          group: 'student',
          title: 'Sinh viên',
          icon: 'student',
        ),
        const SizedBox(height: 16),
        _roleCard(
          group: 'staff',
          title: 'Giáo viên',
          icon: 'teacher',
        ),
      ],
    );
  }
}