import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app/app_theme.dart';
import 'firebase_options.dart';

import 'features/auth/models/app_user.dart';
import 'features/auth/screens/role_selection_page.dart';
import 'features/auth/services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _navigator = GlobalKey<NavigatorState>();
  AppUser? _profile;


  @override
  void initState() {
    super.initState();
  }

  void _onAuthenticated(AppUser profile) {
    _navigator.currentState?.popUntil(
          (route) => route.isFirst,
    );

    setState(() => _profile = profile);
  }

  Future<void> _logout() async {
    await AuthService().signOut();

    if (!mounted) return;

    setState(() => _profile = null);
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;

    return MaterialApp(
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      title: 'MyBAV',
      theme: AppTheme.theme,
      home: profile == null
          ? RoleSelectionPage(
        onAuthenticated: _onAuthenticated,
      )
          : Scaffold(
        appBar: AppBar(
          title: const Text('MyBAV'),
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Xin chào, ${profile.fullName}',
                style: AppTheme.text(20),
              ),
              const SizedBox(height: 12),
              Text(
                'Vai trò: ${profile.role}',
                style: AppTheme.text(14),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _logout,
                child: const Text('Đăng xuất'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}