import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../utils/biometric_lock.dart';
import '../utils/diagnostics_collector.dart';
import '../utils/relay_diagnostic_log.dart';
import 'package:url_launcher/url_launcher.dart';

import '../cubit/sessions_cubit.dart';
import '../l10n/app_localizations.dart';
import '../l10n/locale_controller.dart';
import '../models/zcode_session.dart';
import '../theme/display_preferences.dart';
import '../theme/web_ui_preferences.dart';
import '../theme/theme_controller.dart';
import '../theme/zai_colors.dart';
import '../utils/session_organization.dart';
import '../utils/updated_label.dart';
import '../utils/update_checker.dart';
import '../widgets/add_session_sheet.dart';
import '../widgets/session_card.dart';
import '../widgets/update_dialog.dart';
import 'live_monitor_screen.dart';
import 'viewer_screen.dart';

/// Home screen: the list of saved zcode sessions with add/manage actions.
class SessionsScreen extends StatefulWidget {
  const SessionsScreen({
    super.key,
    required this.themeController,
    required this.localeController,
    required this.displayPreferences,
    required this.diagnostics,
    required this.webUiPreferences,
  });

  final ThemeController themeController;
  final LocaleController localeController;
  final DisplayPreferences displayPreferences;
  final DiagnosticsCollector diagnostics;
  final WebUiPreferences webUiPreferences;

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  String _query = '';
  bool _showArchived = false;
  String? _deviceGroup;
  bool _onboarded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSession(context),
        icon: const Icon(Icons.add, size: 18),
        label: Text(l10n.addSession),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SessionsHeader(
              onAbout: () => _showAbout(context),
              themeController: widget.themeController,
              localeController: widget.localeController,
              displayPreferences: widget.displayPreferences,
              diagnostics: widget.diagnostics,
              webUiPreferences: widget.webUiPreferences,
            ),
            Expanded(
              child: BlocBuilder<SessionsCubit, SessionsState>(
                builder: (context, state) {
                  final visible = SessionOrganization.filter(
                    sessions: state.sessions,
                    query: _query,
                    showArchived: _showArchived,
                    deviceGroup: _deviceGroup,
                  );
                  final groups = SessionOrganization.groupByDevice(visible);
                  return RefreshIndicator(
                    color: colors.foreground,
                    backgroundColor: colors.card,
                    onRefresh: () async =>
                        context.read<SessionsCubit>().loadSessions(),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                      children: [
                        if (!_onboarded && state.sessions.isNotEmpty)
                          _OnboardingCard(
                            title: l10n.sessionOnboardingTitle,
                            body: l10n.sessionOnboardingBody,
                            onDismiss: () => setState(() => _onboarded = true),
                          ),
                        if (!_onboarded && state.sessions.isEmpty)
                          _OnboardingCard(
                            title: l10n.sessionOnboardingTitle,
                            body: l10n.sessionOnboardingBody,
                            onDismiss: () => setState(() => _onboarded = true),
                          ),
                        const _InfoBanner(),
                        const SizedBox(height: 12),
                        TextField(
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: l10n.sessionSearchHint,
                            prefixIcon: const Icon(Icons.search_rounded, size: 18),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.close_rounded, size: 16),
                                    onPressed: () => setState(() => _query = ''),
                                  ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilterChip(
                              label: Text(l10n.sessionShowArchived),
                              selected: _showArchived,
                              onSelected: (v) =>
                                  setState(() => _showArchived = v),
                            ),
                            if (_deviceGroup != null)
                              FilterChip(
                                label: Text(_deviceGroup!),
                                selected: true,
                                onSelected: (_) =>
                                    setState(() => _deviceGroup = null),
                              ),
                            ActionChip(
                              label: Text(l10n.sessionImport),
                              onPressed: () => _importSessions(context),
                            ),
                            ActionChip(
                              label: Text(l10n.sessionExport),
                              onPressed: () => _exportSessions(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _SectionHeader(count: visible.length),
                        const SizedBox(height: 12),
                        if (visible.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: Text(
                                state.isEmpty ? l10n.noSavedSessions : l10n.liveNoMatchingTasks,
                                style: TextStyle(
                                  color: colors.foregroundSubtle,
                                ),
                              ),
                            ),
                          ),
                        for (final entry in groups.entries) ...[
                          if (groups.length > 1) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                              child: InkWell(
                                onTap: () => setState(() =>
                                    _deviceGroup = _deviceGroup == entry.key
                                        ? null
                                        : entry.key),
                                child: Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: colors.foregroundSubtle,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          for (final session in entry.value) ...[
                            const SizedBox(height: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (session.ttlRemaining != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
                                    child: Text(
                                      session.ttlRemaining == Duration.zero
                                          ? l10n.sessionTokenExpired
                                          : l10n.sessionTokenExpiresIn(
                                              compactAgeLabel(
                                                l10n,
                                                DateTime.now()
                                                    .add(session.ttlRemaining!),
                                              ),
                                            ),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: session.ttlRemaining == Duration.zero
                                            ? colors.destructive
                                            : colors.foregroundSubtlest,
                                      ),
                                    ),
                                  ),
                                SessionCard(
                              session: session,
                              onOpen: () => _open(context, session),
                              onLive: () => _openLive(context, session),
                              onRename: () => _rename(context, session),
                              onCopy: () => _copy(context, session),
                              onShare: () => _share(context, session),
                              onDelete: () => _confirmDelete(context, session),
                              onToggleArchive: () => context
                                  .read<SessionsCubit>()
                                  .setArchived(session.sid, !session.archived),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportSessions(BuildContext context) async {
    final sessions = context.read<SessionsCubit>().state.sessions;
    await SharePlus.instance.share(
      ShareParams(
        text: SessionOrganization.encodeExport(sessions),
        subject: AppLocalizations.of(context).sessionExport,
      ),
    );
  }

  Future<void> _importSessions(BuildContext context) async {
    final raw = await Clipboard.getData(Clipboard.kTextPlain);
    final text = raw?.text?.trim();
    if (text == null || text.isEmpty) return;
    await context.read<SessionsCubit>().importSessions(text);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).sessionAdded)),
    );
  }

  Future<void> _addSession(BuildContext context) async {
    final cubit = context.read<SessionsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final raw = await AddSessionSheet.show(context);
    if (raw == null || !context.mounted) return;

    final l10n = AppLocalizations.of(context);
    final candidate = ZcodeSession.tryParse(raw);
    if (candidate != null &&
        SessionOrganization.duplicatesForDevice(cubit.state.sessions, candidate)
            .isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppLocalizations.of(dialogContext).sessionSameDeviceHint),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(AppLocalizations.of(dialogContext).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(AppLocalizations.of(dialogContext).save),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    final outcome = await cubit.addOrRefreshFromLink(raw);
    final text = switch (outcome) {
      AddOutcome.added => l10n.sessionAdded,
      AddOutcome.refreshed => l10n.sessionTokenRefreshed,
      AddOutcome.invalid => l10n.couldNotParseLink,
    };
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  void _open(BuildContext context, ZcodeSession session) {
    context.read<SessionsCubit>().markOpened(session.sid);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ViewerScreen(session: session)),
    );
  }

  void _openLive(BuildContext context, ZcodeSession session) {
    context.read<SessionsCubit>().markOpened(session.sid);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LiveMonitorScreen(session: session)),
    );
  }

  Future<void> _rename(BuildContext context, ZcodeSession session) async {
    final cubit = context.read<SessionsCubit>();
    final controller = TextEditingController(text: session.label ?? '');
    final label = await showDialog<String?>(
      context: context,
      builder: (context) {
        final dialogL10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(dialogL10n.sessionName),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: session.deviceName,
            ),
            onSubmitted: (v) => Navigator.of(context).pop(v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(''),
              child: Text(dialogL10n.reset),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: Text(dialogL10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: Text(dialogL10n.save),
            ),
          ],
        );
      },
    );
    if (label == null) return;
    await cubit.rename(session.sid, label.trim().isEmpty ? null : label.trim());
  }

  Future<void> _copy(BuildContext context, ZcodeSession session) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _ShareChoiceDialog(
        title: l10n.copyLink,
        safeLabel: l10n.sessionCopySafeIdentity,
        fullLabel: l10n.copyLink,
      ),
    );
    if (choice == null || !context.mounted) return;
    final text = choice == 'safe' ? session.safeIdentity : session.url;
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text(l10n.linkCopied)));
  }

  Future<void> _share(BuildContext context, ZcodeSession session) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.sessionShareWarningTitle),
        content: Text(l10n.sessionShareWarningBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.sessionShareConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await SharePlus.instance.share(
      ShareParams(
        text: session.url,
        subject: l10n.shareSubject(session.displayName),
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, ZcodeSession session) async {
    final cubit = context.read<SessionsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        final colors = ZaiColors.of(context);
        return AlertDialog(
          title: Text(l10n.deleteSessionTitle),
          content: Text(l10n.deleteSessionBody(session.displayName)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.destructive,
                foregroundColor: colors.destructiveForeground,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
    if (confirmed == true) await cubit.delete(session.sid);
  }

  Future<void> _showFeedback(BuildContext context) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final version = '${packageInfo.version}+${packageInfo.buildNumber}';
    final diagnostics = context.read<DiagnosticsCollector>();
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    var includeLogs = true;
    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l10n.feedbackTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: l10n.feedbackDescription,
                  border: const OutlineInputBorder(),
                ),
              ),
              CheckboxListTile(
                dense: true,
                value: includeLogs,
                onChanged: (v) => setState(() => includeLogs = v ?? false),
                title: Text(l10n.feedbackIncludeLogs),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.feedbackSubmit),
            ),
          ],
        ),
      ),
    );
    if (sent != true || !context.mounted) return;
    final body = StringBuffer()
      ..writeln(controller.text.trim())
      ..writeln()
      ..writeln('---')
      ..writeln('App: ZCode Remote $version');
    if (includeLogs) {
      final report = diagnostics.exportReport();
      if (report.isNotEmpty) {
        body
          ..writeln()
          ..writeln('Diagnostics:')
          ..writeln(report);
      }
    }
    final uri = Uri(
      scheme: 'mailto',
      path: 'serjsivkov@gmail.com',
      queryParameters: {
        'subject': 'ZCode Remote bug report',
        'body': body.toString(),
      },
    );
    if (!await launchUrl(uri)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.feedbackNoMail)),
        );
      }
    }
  }

  Future<void> _showAbout(BuildContext context) async {
    final diagnostics = context.read<DiagnosticsCollector>();
    final webUiPreferences = context.read<WebUiPreferences>();
    final packageInfo = await PackageInfo.fromPlatform();
    if (!context.mounted) return;
    final version = '${packageInfo.version}+${packageInfo.buildNumber}';
    showDialog(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        final colors = ZaiColors.of(context);
        return AlertDialog(
          title: Text(l10n.aboutTitle),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.appTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.versionLabel(version),
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtle,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.aboutDescription,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtle,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                _AboutLink(
                  icon: Icons.system_update_alt_rounded,
                  label: l10n.checkForUpdates,
                  onTap: () => _checkUpdate(context),
                ),
                const SizedBox(height: 8),
                ListenableBuilder(
                  listenable: webUiPreferences,
                  builder: (context, _) => Column(
                    children: [
                      CheckboxListTile(
                        dense: true,
                        value: webUiPreferences.reactionsEnabled,
                        onChanged: (v) => webUiPreferences
                            .setReactions(v ?? false),
                        title: Text(l10n.reactionLike),
                      ),
                      CheckboxListTile(
                        dense: true,
                        value: webUiPreferences.notificationsEnabled,
                        onChanged: (v) => webUiPreferences
                            .setNotifications(v ?? false),
                        title: Text(l10n.settingsNotifications),
                      ),
                      CheckboxListTile(
                        dense: true,
                        value: webUiPreferences.performanceMode,
                        onChanged: (v) => webUiPreferences
                            .setPerformanceMode(v ?? false),
                        title: Text(l10n.settingsPerformance),
                      ),
                      CheckboxListTile(
                        dense: true,
                        value: webUiPreferences.compactLayout,
                        onChanged: (v) => webUiPreferences
                            .setCompactLayout(v ?? false),
                        title: Text(l10n.layoutCompact),
                      ),
                    ],
                  ),
                ),
                ListenableBuilder(
                  listenable: diagnostics,
                  builder: (context, _) => Column(
                    children: [
                      CheckboxListTile(
                        dense: true,
                        value: diagnostics.crashReportingEnabled,
                        onChanged: (v) => diagnostics
                            .setCrashReportingEnabled(v ?? false),
                        title: Text(l10n.crashReportingOptIn),
                      ),
                      CheckboxListTile(
                        dense: true,
                        value: diagnostics.telemetryEnabled,
                        onChanged: (v) =>
                            diagnostics.setTelemetryEnabled(v ?? false),
                        title: Text(l10n.anonymousAnalyticsOptIn),
                      ),
                    ],
                  ),
                ),
                _AboutLink(
                  icon: Icons.feedback_outlined,
                  label: l10n.feedbackTitle,
                  onTap: () => _showFeedback(context),
                ),
                const SizedBox(height: 8),
                _AboutLink(
                  icon: Icons.bug_report_outlined,
                  label: l10n.exportDiagnosticLog,
                  onTap: () async {
                    final file = await relayDiagnosticLog.exportFile();
                    if (!context.mounted) return;
                    if (file == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.diagnosticLogEmpty)),
                      );
                      return;
                    }
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(file.path)],
                        subject: l10n.exportDiagnosticLog,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                _ExpandableSection(
                  icon: Icons.description_outlined,
                  title: l10n.licenseTitle,
                  body: l10n.licenseMitBody,
                ),
                const SizedBox(height: 8),
                _ExpandableSection(
                  icon: Icons.gavel_outlined,
                  title: l10n.termsOfUseTitle,
                  body: l10n.termsOfUseBody,
                ),
                const SizedBox(height: 8),
                _AboutLink(
                  icon: Icons.library_books_outlined,
                  label: l10n.openSourceLicenses,
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: l10n.appTitle,
                    applicationVersion: version,
                  ),
                ),
                const SizedBox(height: 8),
                _AboutLink(
                  icon: Icons.code_rounded,
                  label: l10n.githubProject,
                  url: 'https://github.com/SerjSivkov/zcode_remote',
                ),
                const SizedBox(height: 8),
                _AboutLink(
                  icon: Icons.favorite_outline_rounded,
                  label: l10n.donate,
                  url: 'https://pay.cloudtips.ru/p/e57334e4',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.close),
            ),
          ],
        );
      },
    );
  }

  Future<void> _checkUpdate(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        final colors = ZaiColors.of(context);
        return AlertDialog(
          content: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.foregroundSubtle,
                ),
              ),
              const SizedBox(width: 16),
              Text(l10n.checkingForUpdates),
            ],
          ),
        );
      },
    );

    final prefs = await SharedPreferences.getInstance();
    final result = await checkForUpdateWithCache(prefs, ignoreCache: true);
    if (!context.mounted) return;
    Navigator.of(context).pop();

    final l10n = AppLocalizations.of(context);
    if (result.hasError) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.couldNotCheckForUpdates)),
      );
      return;
    }

    if (result.info == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.latestVersion)),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => UpdateDialog(update: result.info!),
    );
  }
}

class _SessionsHeader extends StatelessWidget {
  const _SessionsHeader({
    required this.onAbout,
    required this.themeController,
    required this.localeController,
    required this.displayPreferences,
    required this.diagnostics,
    required this.webUiPreferences,
  });

  final VoidCallback onAbout;
  final ThemeController themeController;
  final LocaleController localeController;
  final DisplayPreferences displayPreferences;
  final DiagnosticsCollector diagnostics;
  final WebUiPreferences webUiPreferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.header,
        border: Border(
          bottom: BorderSide(color: colors.border),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.appTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: colors.foreground,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.savedRemoteSessions,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtle,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 24,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _LocaleMenuButton(localeController: localeController),
                const SizedBox(width: 4),
                _DisplayMenuButton(displayPreferences: displayPreferences),
                const SizedBox(width: 4),
                _BiometricToggleButton(),
                const SizedBox(width: 4),
                _ThemeMenuButton(themeController: themeController),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: l10n.aboutTooltip,
                  onPressed: onAbout,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 24, height: 24),
                  icon: Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: colors.foreground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LocaleMenuButton extends StatelessWidget {
  const _LocaleMenuButton({required this.localeController});

  final LocaleController localeController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) {
        final preference = localeController.preference;
        return PopupMenuButton<LocalePreference>(
          tooltip: l10n.chooseLanguageTooltip,
          offset: const Offset(0, 8),
          padding: EdgeInsets.zero,
          splashRadius: 12,
          constraints: const BoxConstraints(minWidth: 192),
          position: PopupMenuPosition.under,
          itemBuilder: (context) => [
            _localeMenuItem(
              value: LocalePreference.system,
              label: l10n.languageSystemDefault,
              selected: preference == LocalePreference.system,
              colors: colors,
            ),
            _localeMenuItem(
              value: LocalePreference.en,
              label: l10n.languageEnglish,
              selected: preference == LocalePreference.en,
              colors: colors,
            ),
            _localeMenuItem(
              value: LocalePreference.ru,
              label: l10n.languageRussian,
              selected: preference == LocalePreference.ru,
              colors: colors,
            ),
            _localeMenuItem(
              value: LocalePreference.zh,
              label: l10n.languageChinese,
              selected: preference == LocalePreference.zh,
              colors: colors,
            ),
          ],
          onSelected: localeController.setPreference,
          child: SizedBox.square(
            dimension: 24,
            child: Icon(
              Icons.language_rounded,
              size: 16,
              color: colors.foreground,
            ),
          ),
        );
      },
    );
  }

  PopupMenuItem<LocalePreference> _localeMenuItem({
    required LocalePreference value,
    required String label,
    required bool selected,
    required ZaiColors colors,
  }) {
    return PopupMenuItem<LocalePreference>(
      value: value,
      height: 36,
      child: Row(
        children: [
          Expanded(child: Text(label)),
          if (selected)
            Icon(Icons.check, size: 16, color: colors.foregroundSubtle),
        ],
      ),
    );
  }
}

class _ThemeMenuButton extends StatelessWidget {
  const _ThemeMenuButton({required this.themeController});

  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        final preference = themeController.preference;
        return PopupMenuButton<ThemePreference>(
          tooltip: l10n.chooseThemeTooltip,
          offset: const Offset(0, 8),
          padding: EdgeInsets.zero,
          splashRadius: 12,
          constraints: const BoxConstraints(minWidth: 192),
          position: PopupMenuPosition.under,
          itemBuilder: (context) => [
            _themeMenuItem(
              value: ThemePreference.system,
              label: l10n.themeSystemDefault,
              selected: preference == ThemePreference.system,
              colors: colors,
            ),
            _themeMenuItem(
              value: ThemePreference.dark,
              label: l10n.themeDark,
              selected: preference == ThemePreference.dark,
              colors: colors,
            ),
            _themeMenuItem(
              value: ThemePreference.light,
              label: l10n.themeLight,
              selected: preference == ThemePreference.light,
              colors: colors,
            ),
          ],
          onSelected: themeController.setPreference,
          child: SizedBox.square(
            dimension: 24,
            child: Icon(
              Icons.palette_outlined,
              size: 16,
              color: colors.foreground,
            ),
          ),
        );
      },
    );
  }

  PopupMenuItem<ThemePreference> _themeMenuItem({
    required ThemePreference value,
    required String label,
    required bool selected,
    required ZaiColors colors,
  }) {
    return PopupMenuItem<ThemePreference>(
      value: value,
      height: 36,
      child: Row(
        children: [
          Expanded(child: Text(label)),
          if (selected)
            Icon(Icons.check, size: 16, color: colors.foregroundSubtle),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        l10n.sessionsInfoBanner,
        style: TextStyle(
          fontSize: 13,
          height: 1.45,
          color: colors.foregroundSubtle,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.sessionsOnThisDevice,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: colors.foreground,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.sessionsCount(count),
          style: TextStyle(
            fontSize: 13,
            color: colors.foregroundSubtle,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _ExpandableSection extends StatefulWidget {
  const _ExpandableSection({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  State<_ExpandableSection> createState() => _ExpandableSectionState();
}

class _ExpandableSectionState extends State<_ExpandableSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Icon(widget.icon, size: 16, color: colors.foregroundSubtle),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.foreground,
                    ),
                  ),
                ),
                Icon(
                  _expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 16,
                  color: colors.foregroundSubtle,
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 4, 8),
            child: Text(
              widget.body,
              style: TextStyle(
                fontSize: 13,
                color: colors.foregroundSubtle,
                height: 1.45,
              ),
            ),
          ),
      ],
    );
  }
}

class _AboutLink extends StatelessWidget {
  const _AboutLink({
    required this.icon,
    required this.label,
    this.url,
    this.onTap,
  }) : assert(url != null || onTap != null);

  final IconData icon;
  final String label;
  final String? url;
  final VoidCallback? onTap;

  Future<void> _openUrl() async {
    final uri = Uri.parse(url!);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return InkWell(
      onTap: onTap ?? _openUrl,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 16, color: colors.foreground),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.foreground,
                ),
              ),
            ),
            Icon(
              Icons.open_in_new_rounded,
              size: 14,
              color: colors.foregroundSubtle,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      children: [
        const _InfoBanner(),
        const SizedBox(height: 48),
        Icon(
          Icons.cast_rounded,
          size: 40,
          color: colors.foregroundSubtle,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.noSavedSessions,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: colors.foreground,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.emptyStateHint,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: colors.foregroundSubtle,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: OutlinedButton.icon(
            onPressed: onAdd,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.foreground,
              side: BorderSide(color: colors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.add, size: 16),
            label: Text(l10n.addSession),
          ),
        ),
      ],
    );
  }
}

class _ShareChoiceDialog extends StatelessWidget {
  const _ShareChoiceDialog({
    required this.title,
    required this.safeLabel,
    required this.fullLabel,
  });

  final String title;
  final String safeLabel;
  final String fullLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop('safe'),
            icon: const Icon(Icons.shield_outlined, size: 16),
            label: Text(safeLabel),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop('full'),
            child: Text(fullLabel),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({
    required this.title,
    required this.body,
    required this.onDismiss,
  });

  final String title;
  final String body;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.foreground,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded,
                    size: 16, color: colors.foregroundSubtle),
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: colors.foregroundSubtle,
            ),
          ),
        ],
      ),
    );
  }
}

class _DisplayMenuButton extends StatelessWidget {
  const _DisplayMenuButton({required this.displayPreferences});

  final DisplayPreferences displayPreferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return ListenableBuilder(
      listenable: displayPreferences,
      builder: (context, _) => PopupMenuButton<String>(
        tooltip: l10n.chatFontSize,
        padding: EdgeInsets.zero,
        iconSize: 18,
        constraints: const BoxConstraints(minWidth: 200),
        position: PopupMenuPosition.under,
        color: colors.menu,
        itemBuilder: (context) => [
          PopupMenuItem(
            enabled: false,
            height: 32,
            child: Text(
              '${l10n.chatFontSize}: ${(displayPreferences.chatFontScale * 100).round()}%',
              style: TextStyle(fontSize: 12, color: colors.foregroundSubtle),
            ),
          ),
          for (final scale in [
            DisplayPreferences.minFontScale,
            1.0,
            1.15,
            DisplayPreferences.maxFontScale,
          ])
            PopupMenuItem(
              value: scale.toString(),
              height: 36,
              child: Row(
                children: [
                  if (displayPreferences.chatFontScale == scale)
                    Icon(Icons.check_rounded, size: 14, color: colors.primary)
                  else
                    const SizedBox(width: 14),
                  const SizedBox(width: 8),
                  Text('${(scale * 100).round()}%'),
                ],
              ),
            ),
          const PopupMenuDivider(height: 8),
          CheckedPopupMenuItem(
            value: 'dynamic',
            checked: displayPreferences.dynamicColors,
            height: 36,
            child: Text(l10n.dynamicColors),
          ),
        ],
        onSelected: (value) {
          if (value == 'dynamic') {
            unawaited(displayPreferences
                .setDynamicColors(!displayPreferences.dynamicColors));
          } else {
            final scale = double.tryParse(value);
            if (scale != null) {
              unawaited(displayPreferences.setChatFontScale(scale));
            }
          }
        },
        child: SizedBox.square(
          dimension: 24,
          child: Icon(Icons.text_fields_rounded,
              size: 16, color: colors.foreground),
        ),
      ),
    );
  }
}

class _BiometricToggleButton extends StatefulWidget {
  const _BiometricToggleButton();

  @override
  State<_BiometricToggleButton> createState() => _BiometricToggleButtonState();
}

class _BiometricToggleButtonState extends State<_BiometricToggleButton> {
  bool _enabled = false;
  bool _available = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final lock = BiometricLock(prefs);
    final available = await lock.isAvailable();
    if (!mounted) return;
    setState(() {
      _available = available;
      _enabled = lock.enabled;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    return IconButton(
      tooltip: l10n.biometricLock,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 24, height: 24),
      icon: Icon(
        _enabled ? Icons.fingerprint_rounded : Icons.fingerprint_outlined,
        size: 16,
        color: _enabled ? colors.primary : colors.foreground,
      ),
      onPressed: () async {
        final prefs = await SharedPreferences.getInstance();
        final lock = BiometricLock(prefs);
        await lock.setEnabled(!_enabled);
        if (mounted) setState(() => _enabled = lock.enabled);
      },
    );
  }
}
