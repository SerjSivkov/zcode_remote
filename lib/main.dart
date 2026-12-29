import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cubit/sessions_cubit.dart';
import 'data/secure_session_repository.dart';
import 'data/snapshot_cache.dart';
import 'l10n/app_localizations.dart';
import 'l10n/locale_controller.dart';
import 'models/zcode_session.dart';
import 'screens/live_monitor_screen.dart';
import 'screens/sessions_screen.dart';
import 'theme/display_preferences.dart';
import 'theme/web_ui_preferences.dart';
import 'theme/theme_controller.dart';
import 'theme/zai_colors.dart';
import 'utils/biometric_lock.dart';
import 'utils/diagnostics_collector.dart';
import 'utils/in_app_update_service.dart';
import 'utils/incoming_links.dart';
import 'utils/update_checker.dart';
import 'widgets/update_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final repository = SecureSessionRepository(prefs);
  await repository.migrate();
  final themeController = ThemeController.create(prefs);
  final localeController = LocaleController.create(prefs);
  final displayPreferences = DisplayPreferences(prefs);
  final webUiPreferences = WebUiPreferences(prefs);
  final diagnostics = DiagnosticsCollector(prefs)
    ..installHandlers();
  runApp(
    ZcodeRemoteApp(
      repository: repository,
      prefs: prefs,
      themeController: themeController,
      localeController: localeController,
      displayPreferences: displayPreferences,
      diagnostics: diagnostics,
      webUiPreferences: webUiPreferences,
    ),
  );
}

/// Shared route observer used by screens to pause polling when covered.
final RouteObserver<ModalRoute<dynamic>> routeObserver =
    RouteObserver<ModalRoute<dynamic>>();

class ZcodeRemoteApp extends StatefulWidget {
  const ZcodeRemoteApp({
    super.key,
    required this.repository,
    required this.prefs,
    required this.themeController,
    required this.localeController,
    required this.displayPreferences,
    required this.diagnostics,
    required this.webUiPreferences,
  });

  final SecureSessionRepository repository;
  final SharedPreferences prefs;
  final ThemeController themeController;
  final LocaleController localeController;
  final DisplayPreferences displayPreferences;
  final DiagnosticsCollector diagnostics;
  final WebUiPreferences webUiPreferences;

  @override
  State<ZcodeRemoteApp> createState() => _ZcodeRemoteAppState();
}

class _ZcodeRemoteAppState extends State<ZcodeRemoteApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  bool _unlocked = false;
  IncomingLinks? _incomingLinks;
  StreamSubscription<String>? _incomingSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
    _startIncomingLinks();
    _authenticateOnStart();
    _checkInAppUpdate();
  }

  Future<void> _checkInAppUpdate() async {
    final info = await InAppUpdateService().check();
    if (info == null) return;
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    final l10n = AppLocalizations.of(ctx);
    final confirm = await showDialog<bool>(
      context: ctx,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.updateAvailableTitle('')),
        content: Text(l10n.inAppUpdateAvailable),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.later),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.inAppUpdateInstall),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final service = InAppUpdateService();
    if (await service.startFlexibleUpdate()) {
      await service.completeFlexibleUpdate();
    }
  }

  Future<void> _authenticateOnStart() async {
    final lock = BiometricLock(widget.prefs);
    if (!lock.enabled) {
      _unlocked = true;
      return;
    }
    final ctx = _navigatorKey.currentContext;
    final l10n = ctx != null ? AppLocalizations.of(ctx) : null;
    final ok = await lock.authenticate(
      title: l10n?.biometricUnlockTitle ?? 'Unlock ZCode Remote',
      subtitle: l10n?.biometricUnlockSubtitle ?? 'Authenticate',
    );
    _unlocked = ok;
  }

  Future<void> _startIncomingLinks() async {
    final links = IncomingLinks();
    _incomingLinks = links;
    await links.start();
    _incomingSub = links.links.listen((raw) async {
      final cubit = _navigatorKey.currentContext
          ?.read<SessionsCubit>();
      if (cubit == null) return;
      if (raw == 'zcode-remote://open/last') {
        final sessions = await widget.repository.load();
        final last = sessions.where((s) => !s.archived).firstOrNull;
        if (last != null && _navigatorKey.currentContext?.mounted == true) {
          Navigator.of(_navigatorKey.currentContext!).push(
            MaterialPageRoute(
              builder: (_) => LiveMonitorScreen(session: last, prefs: widget.prefs),
            ),
          );
        }
        return;
      }
      final outcome = await cubit.addOrRefreshFromLink(raw);
      if (outcome == AddOutcome.invalid || _navigatorKey.currentContext?.mounted != true) {
        return;
      }
      final sessions = await widget.repository.load();
      final parsed = ZcodeSession.tryParse(raw);
      final target = sessions.where((s) => s.sid == parsed?.sid).firstOrNull;
      if (target != null) {
        Navigator.of(_navigatorKey.currentContext!).push(
          MaterialPageRoute(
            builder: (_) => LiveMonitorScreen(session: target, prefs: widget.prefs),
          ),
        );
      }
    });
  }

  Future<void> _checkForUpdate() async {
    final result = await checkForUpdateWithCache(widget.prefs);
    final navContext = _navigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;
    if (result.info != null) {
      showDialog(
        context: navContext,
        builder: (_) => UpdateDialog(update: result.info!),
      );
    }
  }

  @override
  void dispose() {
    _incomingSub?.cancel();
    _incomingLinks?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: widget.themeController),
        ChangeNotifierProvider<LocaleController>.value(value: widget.localeController),
        ChangeNotifierProvider<DisplayPreferences>.value(value: widget.displayPreferences),
        ChangeNotifierProvider<WebUiPreferences>.value(value: widget.webUiPreferences),
        ChangeNotifierProvider<DiagnosticsCollector>.value(value: widget.diagnostics),
      ],
      child: BlocProvider(
      create: (_) => SessionsCubit(widget.repository)..loadSessions(),
      child: RepositoryProvider<SecureSessionRepository>(
        create: (_) => widget.repository,
        child: RepositoryProvider<SnapshotCache>(
        create: (_) => SnapshotCache(widget.prefs),
        child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.themeController,
          widget.localeController,
        ]),
        builder: (context, _) {
          final dynamicScheme = widget.displayPreferences.dynamicColors
              ? ColorScheme.fromSeed(seedColor: const Color(0xFF6366F1))
              : null;
          return MaterialApp(
            navigatorKey: _navigatorKey,
            navigatorObservers: [routeObserver],
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            debugShowCheckedModeBanner: false,
            theme: widget.displayPreferences.applyDynamicColors(
              ZaiColors.lightTheme(),
              dynamicScheme,
            ),
            darkTheme: widget.displayPreferences.applyDynamicColors(
              ZaiColors.darkTheme(),
              dynamicScheme,
            ),
            themeMode: widget.themeController.themeMode,
            locale: widget.localeController.locale,
            supportedLocales: LocaleController.supportedLocales,
            localeResolutionCallback: LocaleController.resolve,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: _unlocked
                ? SessionsScreen(
                    themeController: widget.themeController,
                    localeController: widget.localeController,
                    displayPreferences: widget.displayPreferences,
                    diagnostics: widget.diagnostics,
                    webUiPreferences: widget.webUiPreferences,
                    prefs: widget.prefs,
                  )
                : _BiometricGate(
                    lock: BiometricLock(widget.prefs),
                    onUnlocked: () => setState(() => _unlocked = true),
                  ),
          );
        },
        ),
        ),
      ),
      ),
    );
  }
}

class _BiometricGate extends StatefulWidget {
  const _BiometricGate({required this.lock, required this.onUnlocked});

  final BiometricLock lock;
  final VoidCallback onUnlocked;

  @override
  State<_BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<_BiometricGate> {
  String? _error;

  @override
  void initState() {
    super.initState();
    // Prompt for the fingerprint as soon as the lock screen appears.
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _error = null);
    try {
      final ok = await widget.lock.authenticate(
        title: l10n.biometricUnlockTitle,
        subtitle: l10n.biometricUnlockSubtitle,
      );
      if (ok && mounted) widget.onUnlocked();
    } on BiometricUnavailableException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded, size: 48, color: colors.primary),
              const SizedBox(height: 16),
              Text(
                l10n.biometricUnlockTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: colors.foreground,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.biometricUnlockSubtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: colors.foregroundSubtle),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: colors.destructive),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _unlock,
                icon: const Icon(Icons.fingerprint_rounded, size: 18),
                label: Text(l10n.biometricUnlockButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
