import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cubit/sessions_cubit.dart';
import 'data/session_repository.dart';
import 'screens/sessions_screen.dart';
import 'utils/update_checker.dart';
import 'widgets/update_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final repository = SessionRepository(prefs);
  runApp(ZcodeRemoteApp(repository: repository, prefs: prefs));
}

class ZcodeRemoteApp extends StatefulWidget {
  const ZcodeRemoteApp({
    super.key,
    required this.repository,
    required this.prefs,
  });

  final SessionRepository repository;
  final SharedPreferences prefs;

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
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4C6EF5),
      brightness: Brightness.dark,
    );

    return BlocProvider(
      create: (_) => SessionsCubit(widget.repository)..loadSessions(),
      child: MaterialApp(
        title: 'ZCode Remote',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          cardTheme: const CardThemeData(elevation: 0),
        ),
        home: const SessionsScreen(),
      ),
    );
  }
}
