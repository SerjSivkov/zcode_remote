import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cubit/sessions_cubit.dart';
import 'data/session_repository.dart';
import 'screens/sessions_screen.dart';
import 'theme/theme_controller.dart';
import 'theme/zai_colors.dart';
import 'utils/update_checker.dart';
import 'widgets/update_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final repository = SessionRepository(prefs);
  final themeController = ThemeController.create(prefs);
  runApp(
    ZcodeRemoteApp(
      repository: repository,
      prefs: prefs,
      themeController: themeController,
    ),
  );
}

class ZcodeRemoteApp extends StatefulWidget {
  const ZcodeRemoteApp({
    super.key,
    required this.repository,
    required this.prefs,
    required this.themeController,
  });

  final SessionRepository repository;
  final SharedPreferences prefs;
  final ThemeController themeController;

  @override
  State<ZcodeRemoteApp> createState() => _ZcodeRemoteAppState();
}

class _ZcodeRemoteAppState extends State<ZcodeRemoteApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  Future<void> _checkForUpdate() async {
    final result = await checkForUpdateWithCache(widget.prefs);
    if (!mounted) return;
    if (result.info != null) {
      showDialog(
        context: context,
        builder: (_) => UpdateDialog(update: result.info!),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SessionsCubit(widget.repository)..loadSessions(),
      child: ListenableBuilder(
        listenable: widget.themeController,
        builder: (context, _) {
          return MaterialApp(
            title: 'ZCode Remote',
            debugShowCheckedModeBanner: false,
            theme: ZaiColors.lightTheme(),
            darkTheme: ZaiColors.darkTheme(),
            themeMode: widget.themeController.themeMode,
            home: SessionsScreen(themeController: widget.themeController),
          );
        },
      ),
    );
  }
}
