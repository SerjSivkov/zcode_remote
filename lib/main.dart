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
  late bool _unlocked;
  IncomingLinks? _incomingLinks;
  StreamSubscription<String>? _incomingSub;
  String? _lastHandledLink;
  DateTime? _lastHandledAt;
  String? _openSessionSid;

  @override
  void initState() {
    super.initState();
    _unlocked = !BiometricLock(widget.prefs).enabled;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdate();
      if (!_unlocked) {
        // Start Fingerprint immediately once the Activity is attached;
        // do not wait for the user to tap "Разблокировать" on the gate.
        _startBiometricUnlock();
      }
    });
    _startIncomingLinks();
    // Unlock is driven by _BiometricGate when the lock is enabled, so don't
    // start a parallel BiometricPrompt here (avoids auth_in_progress).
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

  Future<void> _startBiometricUnlock() async {
    if (_unlocked) return;
    final ctx = _navigatorKey.currentContext;
    final l10n = ctx != null ? AppLocalizations.of(ctx) : null;
    final lock = BiometricLock(widget.prefs);
    try {
      final ok = await lock.authenticate(
        title: l10n?.biometricUnlockTitle ?? 'Unlock ZCode Remote',
        subtitle: l10n?.biometricUnlockSubtitle ?? 'Authenticate',
      );
      if (ok && mounted) setState(() => _unlocked = true);
    } on BiometricUnavailableException catch (_) {
      // Keep the gate visible so the user can retry or disable the lock.
    }
  }

  Future<void> _openSession(ZcodeSession session) async {
    final navigator = _navigatorKey.currentContext == null
        ? null
        : Navigator.of(_navigatorKey.currentContext!);
    if (navigator == null) return;
    if (_openSessionSid == session.sid) {
      // The Live screen for this sid is already open: do not push a second
      // RelayClient for the same device_sid (ws2 rejects parallel sockets).
      return;
    }
    _openSessionSid = session.sid;
    await navigator.push<void>(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: _liveRouteName),
        builder: (_) => LiveMonitorScreen(session: session, prefs: widget.prefs),
      ),
    );
    if (_openSessionSid == session.sid) _openSessionSid = null;
  }

  static const _liveRouteName = '/live-monitor';

  Future<void> _startIncomingLinks() async {
    final links = IncomingLinks();
    _incomingLinks = links;
    final pending = <String>[];
    Future<void> handle(String raw) async {
      // App Links can be delivered twice (initial link + uriLinkStream) and the
      // same session screen can be pushed repeatedly. Opening more than one
      // RelayClient for the same device_sid makes ws2 reject sockets with 401.
      final now = DateTime.now();
      if (raw == _lastHandledLink &&
          _lastHandledAt != null &&
          now.difference(_lastHandledAt!) < const Duration(seconds: 3)) {
        return;
      }
      _lastHandledLink = raw;
      _lastHandledAt = now;
      final context = _navigatorKey.currentContext;
      final cubit = context?.read<SessionsCubit>();
      if (cubit == null || context == null) {
        // App Links can arrive before the first MaterialApp frame is built;
        // queue them until BlocProvider is mounted instead of dropping them.
        pending.add(raw);
        return;
      }
      if (raw == 'zcode-remote://open/last') {
        final sessions = await widget.repository.load();
        final last = sessions.where((s) => !s.archived).firstOrNull;
        if (last != null && context.mounted) {
          await _openSession(last);
        }
        return;
      }
      final outcome = await cubit.addOrRefreshFromLink(raw);
      if (outcome == AddOutcome.invalid || !context.mounted) {
        return;
      }
      final sessions = await widget.repository.load();
      final parsed = ZcodeSession.tryParse(raw);
      final target = sessions.where((s) => s.sid == parsed?.sid).firstOrNull;
      if (target != null && context.mounted) {
        await _openSession(target);
      }
    }

    _incomingSub = links.links.listen((raw) => unawaited(handle(raw)));
    await links.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final queued = List<String>.of(pending);
      pending.clear();
      for (final raw in queued) {
        unawaited(handle(raw));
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
            // Android app links are delivered by Flutter as `pushNamed` with the
            // incoming URL; without a handler `_onUnknownRoute` throws a null
            // check. IncomingLinks already handles these URLs via app_links.
            onUnknownRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => const SizedBox.shrink(),
            ),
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
            home: !_unlocked
                ? _BiometricGate(
                    lock: BiometricLock(widget.prefs),
                    onUnlocked: () => setState(() => _unlocked = true),
                    onRetry: _startBiometricUnlock,
                  )
                : SessionsScreen(
                    themeController: widget.themeController,
                    localeController: widget.localeController,
                    displayPreferences: widget.displayPreferences,
                    diagnostics: widget.diagnostics,
                    webUiPreferences: widget.webUiPreferences,
                    prefs: widget.prefs,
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

class _BiometricGate extends StatelessWidget {
  const _BiometricGate({
    required this.lock,
    required this.onUnlocked,
    required this.onRetry,
  });

  final BiometricLock lock;
  final VoidCallback onUnlocked;
  final VoidCallback onRetry;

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
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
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
