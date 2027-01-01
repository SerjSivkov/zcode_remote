import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../l10n/app_localizations.dart';
import '../data/secure_session_repository.dart';
import '../data/snapshot_cache.dart';
import '../main.dart' show routeObserver;
import '../models/zcode_session.dart';
import '../widgets/add_session_sheet.dart';
import '../widgets/zcode_sign_in_sheet.dart';
import '../relay/live_monitor_cubit.dart';
import '../relay/models/remote_task.dart';
import '../relay/relay_client.dart';
import '../relay/zcode_auth.dart';
import '../theme/zai_colors.dart';
import '../utils/task_organize.dart';
import '../utils/updated_label.dart';
import 'chat_screen.dart';
import 'new_chat_screen.dart';
import 'viewer_screen.dart';

/// Native live monitor for a session — layout and styles mirror the zcode
/// web remote-control workspaces page.
class LiveMonitorScreen extends StatelessWidget {
  const LiveMonitorScreen({
    super.key,
    required this.session,
    required this.prefs,
  });

  final ZcodeSession session;
  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = LiveMonitorCubit(
          session,
          cache: context.read<SnapshotCache>(),
          repository: context.read<SecureSessionRepository>(),
          prefs: prefs,
        );
        unawaited(cubit.signIn());
        unawaited(cubit.enablePushNotifications(AppLocalizations.of(context)));
        // Web v4.2.1 checks `bootstrap-response.desktopAppVersion` and
        // redirects to the canonical web URL when the app version changes.
        // On mobile we surface a one-time banner with a WebView fallback.
        unawaited(_checkBootstrapVersion(cubit, session));
        return cubit;
      },
      child: _LiveMonitorView(session: session),
    );
  }

  static Future<void> _checkBootstrapVersion(
    LiveMonitorCubit cubit,
    ZcodeSession session,
  ) async {
    for (var i = 0; i < 20 && cubit.relay?.state != RelayState.paired; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    final relay = cubit.relay;
    if (relay == null) return;
    try {
      final result = await relay.requestBootstrap().timeout(
            const Duration(seconds: 5),
          );
      final version = result['desktopAppVersion']?.toString().trim();
      if (version != null && version.isNotEmpty && version != session.appVersion) {
        relay.desktopAppVersion = version;
        cubit.reportProtocolMismatch(version);
      }
    } catch (_) {
      // Older desktops do not answer bootstrap-request; native mode continues.
    }
  }

  static void showMismatchDialog(
    BuildContext context, {
    required String version,
    required ZcodeSession session,
  }) {
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.protocolMismatchTitle),
        content: Text(l10n.protocolMismatchBody(version)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.protocolMismatchContinue),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => ViewerScreen(session: session),
                ),
              );
            },
            child: Text(l10n.protocolMismatchOpenWeb),
          ),
        ],
      ),
    );
  }
}

class _LiveMonitorView extends StatefulWidget {
  const _LiveMonitorView({required this.session});

  final ZcodeSession session;

  @override
  State<_LiveMonitorView> createState() => _LiveMonitorViewState();
}

class _LiveMonitorViewState extends State<_LiveMonitorView>
    with WidgetsBindingObserver, RouteAware {
  final Map<String, bool> _expanded = {};
  bool _collapseAll = false;
  TaskOrganizeMode _organizeMode = TaskOrganizeMode.byWorkspace;
  TaskSortBy _sortBy = TaskSortBy.updated;
  String _searchQuery = '';
  bool _showArchived = false;
  TaskStatus? _statusFilter;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _routeVisible = true;
  bool _appActive = true;

  void _syncPolling() {
    final relay = context.read<LiveMonitorCubit>().relay;
    if (relay == null) return;
    final visible = _routeVisible && _appActive;
    relay.setAutoRefreshEnabled(visible);
    if (visible) {
      relay.resumeFromBackground();
    } else {
      relay.suspendForBackground();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.unsubscribe(this);
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
  }

  double? _savedScrollOffset;

  @override
  void didPopNext() {
    _routeVisible = true;
    _syncPolling();
    final offset = _savedScrollOffset;
    if (offset != null) {
      _savedScrollOffset = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(offset.clamp(
            0,
            _scrollController.position.maxScrollExtent,
          ));
        }
      });
    }
  }

  @override
  void didPushNext() {
    _routeVisible = false;
    _syncPolling();
    if (_scrollController.hasClients) {
      _savedScrollOffset = _scrollController.offset;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncPolling();
  }

  bool _isExpanded(WorkspaceGroup group, int index, String? activeId) {
    if (_expanded.containsKey(group.workspacePath)) {
      return _expanded[group.workspacePath]!;
    }
    if (_collapseAll) return false;
    return group.tasks.any((t) => t.taskId == activeId) ||
        (index == 0 && group.hasRunning);
  }

  void _setExpanded(String path, bool value) {
    setState(() {
      _collapseAll = false;
      _expanded[path] = value;
    });
  }

  void _collapseAllWorkspaces() {
    setState(() {
      _collapseAll = true;
      _expanded.clear();
    });
  }

  void _setOrganizeMode(TaskOrganizeMode mode) {
    if (_organizeMode == mode) return;
    setState(() => _organizeMode = mode);
  }

  void _setSortBy(TaskSortBy sortBy) {
    if (_sortBy == sortBy) return;
    setState(() => _sortBy = sortBy);
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RemoteHeader(
              deviceName: widget.session.displayName,
              session: widget.session,
            ),
            Expanded(
              child: BlocBuilder<LiveMonitorCubit, LiveMonitorState>(
                builder: (context, state) {
                  return _RemoteBody(
                    session: widget.session,
                    state: state,
                    organizeMode: _organizeMode,
                    sortBy: _sortBy,
                    isExpanded: _isExpanded,
                    onToggle: _setExpanded,
                    onCollapseAll: _collapseAllWorkspaces,
                    onOrganizeModeChanged: _setOrganizeMode,
                    onSortByChanged: _setSortBy,
                    searchQuery: _searchQuery,
                    onSearchChanged: (q) => setState(() => _searchQuery = q),
                    showArchived: _showArchived,
                    onShowArchivedChanged: (v) =>
                        setState(() => _showArchived = v),
                    statusFilter: _statusFilter,
                    onStatusFilterChanged: (v) =>
                        setState(() => _statusFilter = v),
                    scrollController: _scrollController,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Header: title with device name and connection subtitle.
class _RemoteHeader extends StatelessWidget {
  const _RemoteHeader({required this.deviceName, required this.session});

  final String deviceName;
  final ZcodeSession session;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.header,
        border: Border(
          bottom: BorderSide(color: colors.border),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(8, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: l10n.backTooltip,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            icon: Icon(
              Icons.chevron_left_rounded,
              size: 22,
              color: colors.foreground,
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: colors.foreground,
                      height: 1.3,
                    ),
                    children: [
                      TextSpan(text: l10n.remoteControlTitle),
                      if (deviceName.trim().isNotEmpty) ...[
                        TextSpan(
                          text: ' · ',
                          style: TextStyle(color: colors.foregroundSubtle),
                        ),
                        TextSpan(
                          text: deviceName.trim(),
                          style: TextStyle(
                            color: colors.foregroundSubtle,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                _ConnectionSubtitle(session: session),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionSubtitle extends StatefulWidget {
  const _ConnectionSubtitle({required this.session});

  final ZcodeSession session;

  @override
  State<_ConnectionSubtitle> createState() => _ConnectionSubtitleState();
}

class _ConnectionSubtitleState extends State<_ConnectionSubtitle> {
  String? _shownMismatchVersion;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return BlocConsumer<LiveMonitorCubit, LiveMonitorState>(
      listenWhen: (a, b) =>
          b.protocolMismatchVersion != null &&
          b.protocolMismatchVersion != a.protocolMismatchVersion &&
          b.protocolMismatchVersion != _shownMismatchVersion,
      listener: (context, state) {
        final version = state.protocolMismatchVersion;
        if (version == null) return;
        _shownMismatchVersion = version;
        LiveMonitorScreen.showMismatchDialog(
          context,
          version: version,
          session: widget.session,
        );
      },
      buildWhen: (a, b) => a.relayState != b.relayState,
      builder: (context, state) {
        final label = switch (state.relayState) {
          RelayState.idle => l10n.relayWaiting,
          RelayState.connecting => l10n.relayConnecting,
          RelayState.reconnecting => l10n.relayConnecting,
          RelayState.authenticating => l10n.relayAuthenticating,
          RelayState.waiting => l10n.relayDesktopOffline,
          RelayState.paired => l10n.relayConnected,
          RelayState.failed => l10n.relayConnectionLost,
        };
        return Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: colors.foregroundSubtle,
            height: 1.35,
          ),
        );
      },
    );
  }
}

class _RemoteBody extends StatelessWidget {
  const _RemoteBody({
    required this.session,
    required this.state,
    required this.organizeMode,
    required this.sortBy,
    required this.isExpanded,
    required this.onToggle,
    required this.onCollapseAll,
    required this.onOrganizeModeChanged,
    required this.onSortByChanged,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.showArchived,
    required this.onShowArchivedChanged,
    required this.statusFilter,
    required this.onStatusFilterChanged,
    this.scrollController,
  });

  final ZcodeSession session;
  final LiveMonitorState state;
  final TaskOrganizeMode organizeMode;
  final TaskSortBy sortBy;
  final bool Function(WorkspaceGroup group, int index, String? activeId)
      isExpanded;
  final void Function(String path, bool value) onToggle;
  final VoidCallback onCollapseAll;
  final ValueChanged<TaskOrganizeMode> onOrganizeModeChanged;
  final ValueChanged<TaskSortBy> onSortByChanged;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final bool showArchived;
  final ValueChanged<bool> onShowArchivedChanged;
  final TaskStatus? statusFilter;
  final ValueChanged<TaskStatus?> onStatusFilterChanged;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    if (!state.hasData) {
      final error = state.error ?? '';
      if (error.contains('session-expired') ||
          error.contains('session-conflict') ||
          error.contains('device-not-owned') ||
          error.contains('auth-required')) {
        final conflict = error.contains('session-conflict');
        final needsSignIn = error.contains('auth-required') ||
            error.contains('device-not-owned');
        return _TokenRefreshPrompt(
          title: needsSignIn ? l10n.zcodeSignInTitle : (conflict ? l10n.sessionConflictTitle : l10n.sessionExpiredTitle),
          body: needsSignIn ? l10n.zcodeSignInBody : (conflict ? l10n.sessionConflictBody : l10n.sessionExpiredBody),
          actionLabel: needsSignIn ? l10n.zcodeSignInTitle : l10n.refreshTokenAction,
          onRefresh: () async {
            if (needsSignIn) {
              // Clear the stale JWT first, like web `switchAccount()` does:
              // otherwise ZcodeSignInSheet.show() would reuse the rejected
              // session and immediately fail with AUTH_FAILED again.
              await ZcodeAuthService().clearSession();
              if (!context.mounted) return;
              final signed = await ZcodeSignInSheet.show(context);
              if (signed != null && context.mounted) {
                await context.read<LiveMonitorCubit>().signIn();
              }
              return;
            }
            final link = await AddSessionSheet.show(context);
            if (link != null && context.mounted) {
              await context.read<LiveMonitorCubit>().refreshToken(link);
            }
          },
        );
      }
      if (state.relayState == RelayState.failed) {
        return _StatusMessage(
          icon: Icons.cloud_off_rounded,
          text: state.error ?? l10n.noConnectionToRelay,
          actionLabel: l10n.reconnect,
          onAction: () => context.read<LiveMonitorCubit>().reconnect(),
        );
      }
      if (state.relayState == RelayState.waiting) {
        return _StatusMessage(
          icon: Icons.desktop_access_disabled_rounded,
          text: l10n.desktopOfflineDataHint,
        );
      }
      return Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: colors.foregroundSubtle,
          ),
        ),
      );
    }

    final query = searchQuery.trim().toLowerCase();
    final allTasks = state.snapshot?.tasks ?? const <RemoteTask>[];
    final tasks = allTasks.where((t) {
      if (!showArchived && t.archived) return false;
      if (statusFilter != null && t.status != statusFilter) return false;
      if (query.isEmpty) return true;
      return t.title.toLowerCase().contains(query) ||
          t.workspacePath.toLowerCase().contains(query) ||
          t.workspaceLabel.toLowerCase().contains(query) ||
          t.taskId.toLowerCase().contains(query);
    }).toList(growable: false);
    final groups = query.isEmpty && showArchived
        ? sortWorkspaceGroups(state.groupedWorkspaces, sortBy)
        : sortWorkspaceGroups(
            groupTasksByWorkspace(tasks, state.snapshot?.workspaces ?? const []),
            sortBy,
          );
    final activeId = state.snapshot?.activeTaskId;
    final taskCount = tasks.length;
    final byWorkspace = organizeMode == TaskOrganizeMode.byWorkspace;

    return RefreshIndicator(
      color: colors.foreground,
      backgroundColor: colors.card,
      onRefresh: () async => context.read<LiveMonitorCubit>().refresh(),
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          const _InfoBanner(),
          const SizedBox(height: 12),
          TextField(
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              isDense: true,
              hintText: l10n.liveSearchHint,
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () => onSearchChanged(''),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _SectionHeader(
            workspaceCount: groups.length,
            taskCount: taskCount,
            showCollapseAll: byWorkspace,
            organizeMode: organizeMode,
            sortBy: sortBy,
            onCollapseAll: onCollapseAll,
            onOrganizeModeChanged: onOrganizeModeChanged,
            onSortByChanged: onSortByChanged,
            onRefresh: () => context.read<LiveMonitorCubit>().refresh(),
            showArchived: showArchived,
            statusFilter: statusFilter,
            onStatusFilterChanged: onStatusFilterChanged,
            onToggleArchived: () => onShowArchivedChanged(!showArchived),
          ),
          const SizedBox(height: 12),
          if (byWorkspace)
            ..._workspaceChildren(
              context: context,
              groups: groups,
              activeId: activeId,
            )
          else
            ..._timelineChildren(
              context: context,
              tasks: tasks,
              activeId: activeId,
            ),
        ],
      ),
    );
  }

  List<Widget> _workspaceChildren({
    required BuildContext context,
    required List<WorkspaceGroup> groups,
    required String? activeId,
  }) {
    final l10n = AppLocalizations.of(context);
    if (groups.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: _StatusMessage(
            icon: Icons.inbox_rounded,
            text: l10n.noWorkspacesOrTasks,
          ),
        ),
      ];
    }
    return [
      for (var i = 0; i < groups.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _WorkspaceCard(
          group: groups[i],
          activeTaskId: activeId,
          sortBy: sortBy,
          expanded: isExpanded(groups[i], i, activeId),
          onToggle: (v) => onToggle(groups[i].workspacePath, v),
        ),
      ],
    ];
  }

  List<Widget> _timelineChildren({
    required BuildContext context,
    required List<RemoteTask> tasks,
    required String? activeId,
  }) {
    final l10n = AppLocalizations.of(context);
    if (tasks.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: _StatusMessage(
            icon: Icons.inbox_rounded,
            text: l10n.noWorkspacesOrTasks,
          ),
        ),
      ];
    }
    final buckets = groupTasksByTimeline(tasks, sortBy);
    return [
      for (var i = 0; i < buckets.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _TimelineBucketSection(
          bucket: buckets[i],
          activeTaskId: activeId,
          sortBy: sortBy,
        ),
      ],
    ];
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner();

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        l10n.liveInfoBanner,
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
  const _SectionHeader({
    required this.workspaceCount,
    required this.taskCount,
    required this.showCollapseAll,
    required this.organizeMode,
    required this.sortBy,
    required this.onCollapseAll,
    required this.onOrganizeModeChanged,
    required this.onSortByChanged,
    required this.onRefresh,
    required this.showArchived,
    required this.statusFilter,
    required this.onStatusFilterChanged,
    required this.onToggleArchived,
  });

  final int workspaceCount;
  final int taskCount;
  final bool showCollapseAll;
  final TaskOrganizeMode organizeMode;
  final TaskSortBy sortBy;
  final VoidCallback onCollapseAll;
  final ValueChanged<TaskOrganizeMode> onOrganizeModeChanged;
  final ValueChanged<TaskSortBy> onSortByChanged;
  final VoidCallback onRefresh;
  final bool showArchived;
  final TaskStatus? statusFilter;
  final ValueChanged<TaskStatus?> onStatusFilterChanged;
  final VoidCallback onToggleArchived;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.workspacesAndTasksTitle,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colors.foreground,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.workspaceTaskSummary(workspaceCount, taskCount),
                style: TextStyle(
                  fontSize: 13,
                  color: colors.foregroundSubtle,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (showCollapseAll)
              _GhostIconButton(
                tooltip: l10n.collapseAllWorkspacesTooltip,
                icon: Icons.keyboard_double_arrow_up_rounded,
                onPressed: onCollapseAll,
              ),
            _OrganizeMenuButton(
              organizeMode: organizeMode,
              sortBy: sortBy,
              showArchived: showArchived,
              statusFilter: statusFilter,
              onStatusFilterChanged: onStatusFilterChanged,
              onOrganizeModeChanged: onOrganizeModeChanged,
              onSortByChanged: onSortByChanged,
              onToggleArchived: onToggleArchived,
            ),
            _GhostIconButton(
              tooltip: l10n.refreshWorkspacesTasksTooltip,
              icon: Icons.refresh_rounded,
              onPressed: onRefresh,
            ),
          ],
        ),
      ],
    );
  }
}

enum _OrganizeMenuAction {
  byWorkspace,
  timeline,
  sortCreated,
  sortUpdated,
  showArchived,
  statusAll,
  statusRunning,
  statusCompleted,
  statusError,
}

class _OrganizeMenuButton extends StatelessWidget {
  const _OrganizeMenuButton({
    required this.organizeMode,
    required this.sortBy,
    required this.showArchived,
    required this.statusFilter,
    required this.onStatusFilterChanged,
    required this.onOrganizeModeChanged,
    required this.onSortByChanged,
    required this.onToggleArchived,
  });

  final TaskOrganizeMode organizeMode;
  final TaskSortBy sortBy;
  final bool showArchived;
  final TaskStatus? statusFilter;
  final ValueChanged<TaskStatus?> onStatusFilterChanged;
  final ValueChanged<TaskOrganizeMode> onOrganizeModeChanged;
  final ValueChanged<TaskSortBy> onSortByChanged;
  final VoidCallback onToggleArchived;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: 24,
      height: 24,
      child: PopupMenuButton<_OrganizeMenuAction>(
        tooltip: l10n.organizeTasks,
        offset: const Offset(0, 28),
        position: PopupMenuPosition.under,
        color: colors.menu,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.border),
        ),
        constraints: const BoxConstraints(minWidth: 208, maxWidth: 208),
        padding: EdgeInsets.zero,
        splashRadius: 12,
        onSelected: (action) {
          switch (action) {
            case _OrganizeMenuAction.byWorkspace:
              onOrganizeModeChanged(TaskOrganizeMode.byWorkspace);
            case _OrganizeMenuAction.timeline:
              onOrganizeModeChanged(TaskOrganizeMode.timeline);
            case _OrganizeMenuAction.sortCreated:
              onSortByChanged(TaskSortBy.created);
            case _OrganizeMenuAction.sortUpdated:
              onSortByChanged(TaskSortBy.updated);
            case _OrganizeMenuAction.showArchived:
              onToggleArchived();
            case _OrganizeMenuAction.statusAll:
              onStatusFilterChanged(null);
            case _OrganizeMenuAction.statusRunning:
              onStatusFilterChanged(TaskStatus.running);
            case _OrganizeMenuAction.statusCompleted:
              onStatusFilterChanged(TaskStatus.completed);
            case _OrganizeMenuAction.statusError:
              onStatusFilterChanged(TaskStatus.error);
          }
        },
        itemBuilder: (context) => [
          _menuLabel(context, l10n.organizeTasks),
          _radioItem(
            context,
            value: _OrganizeMenuAction.byWorkspace,
            checked: organizeMode == TaskOrganizeMode.byWorkspace,
            icon: Icons.folder_open_outlined,
            label: l10n.byWorkspace,
          ),
          _radioItem(
            context,
            value: _OrganizeMenuAction.timeline,
            checked: organizeMode == TaskOrganizeMode.timeline,
            icon: Icons.schedule_rounded,
            label: l10n.timeline,
          ),
          const PopupMenuDivider(height: 8),
          _menuLabel(context, l10n.sortBy),
          _radioItem(
            context,
            value: _OrganizeMenuAction.sortCreated,
            checked: sortBy == TaskSortBy.created,
            icon: Icons.add_comment_outlined,
            label: l10n.sortCreatedTime,
          ),
          _radioItem(
            context,
            value: _OrganizeMenuAction.sortUpdated,
            checked: sortBy == TaskSortBy.updated,
            icon: Icons.mark_chat_read_outlined,
            label: l10n.sortUpdatedTime,
          ),
          const PopupMenuDivider(height: 8),
          _radioItem(
            context,
            value: _OrganizeMenuAction.showArchived,
            checked: showArchived,
            icon: Icons.archive_outlined,
            label: l10n.liveShowArchived,
          ),
          const PopupMenuDivider(height: 8),
          _menuLabel(context, l10n.liveStatusFilter),
          _radioItem(
            context,
            value: _OrganizeMenuAction.statusAll,
            checked: statusFilter == null,
            icon: Icons.filter_list_rounded,
            label: l10n.liveStatusAll,
          ),
          _radioItem(
            context,
            value: _OrganizeMenuAction.statusRunning,
            checked: statusFilter == TaskStatus.running,
            icon: Icons.autorenew_rounded,
            label: l10n.taskStatusRunning,
          ),
          _radioItem(
            context,
            value: _OrganizeMenuAction.statusCompleted,
            checked: statusFilter == TaskStatus.completed,
            icon: Icons.check_circle_outline,
            label: l10n.taskStatusDone,
          ),
          _radioItem(
            context,
            value: _OrganizeMenuAction.statusError,
            checked: statusFilter == TaskStatus.error,
            icon: Icons.error_outline,
            label: l10n.taskStatusError,
          ),
        ],
        child: Icon(
          Icons.tune_rounded,
          size: 14,
          color: colors.foreground,
        ),
      ),
    );
  }

  static PopupMenuEntry<_OrganizeMenuAction> _menuLabel(
    BuildContext context,
    String text,
  ) {
    final colors = ZaiColors.of(context);
    return PopupMenuItem<_OrganizeMenuAction>(
      enabled: false,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: colors.foregroundSubtlest,
        ),
      ),
    );
  }

  static PopupMenuEntry<_OrganizeMenuAction> _radioItem(
    BuildContext context, {
    required _OrganizeMenuAction value,
    required bool checked,
    required IconData icon,
    required String label,
  }) {
    final colors = ZaiColors.of(context);
    return PopupMenuItem<_OrganizeMenuAction>(
      value: value,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: colors.foreground,
              ),
            ),
          ),
          if (checked)
            Icon(
              Icons.check,
              size: 16,
              color: colors.foregroundSubtle,
            ),
        ],
      ),
    );
  }
}

class _GhostIconButton extends StatelessWidget {
  const _GhostIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return SizedBox(
      width: 24,
      height: 24,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 24, height: 24),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: const Size(24, 24),
          padding: EdgeInsets.zero,
        ),
        icon: Icon(icon, size: 14, color: colors.foreground),
      ),
    );
  }
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({
    required this.group,
    required this.activeTaskId,
    required this.sortBy,
    required this.expanded,
    required this.onToggle,
  });

  final WorkspaceGroup group;
  final String? activeTaskId;
  final TaskSortBy sortBy;
  final bool expanded;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final kind = group.kind.trim();
    final kindLabel = kind.isEmpty || kind.toLowerCase() == 'local'
        ? l10n.workspaceKindLocal
        : '${kind[0].toUpperCase()}${kind.substring(1).toLowerCase()}';

    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => onToggle(!expanded),
                    borderRadius: BorderRadius.circular(6),
                    child: Row(
                      children: [
                        _FolderIcon(expanded: expanded),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      group.displayLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: colors.foreground,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _KindBadge(label: kindLabel),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                group.workspacePath,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontFamily: 'monospace',
                                  color: colors.foregroundSubtlest,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                updatedLabel(l10n, group.updatedAt),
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
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.tasksCount(group.taskCount),
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.foregroundSubtle,
                              ),
                            ),
                            Icon(
                              expanded
                                  ? Icons.expand_more_rounded
                                  : Icons.chevron_right_rounded,
                              size: 16,
                              color: colors.foregroundSubtle,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _NewChatButton(group: group),
              ],
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, thickness: 1, color: colors.border),
            if (group.tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.noTasksInWorkspace,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.foregroundSubtle,
                    ),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Column(
                  children: [
                    for (final task in group.tasks)
                      _TaskRow(
                        task: task,
                        isActive: task.taskId == activeTaskId,
                        sortBy: sortBy,
                        showWorkspace: false,
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _FolderIcon extends StatelessWidget {
  const _FolderIcon({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return SizedBox(
      width: 32,
      height: 32,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Icon(
            expanded ? Icons.folder_open_outlined : Icons.folder_outlined,
            size: 16,
            color: colors.foregroundSubtle,
          ),
        ),
      ),
    );
  }
}

class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          height: 1.0,
          color: colors.foregroundSubtle,
        ),
      ),
    );
  }
}

class _NewChatButton extends StatelessWidget {
  const _NewChatButton({required this.group});

  final WorkspaceGroup group;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: 24,
      height: 24,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            final relay = context.read<LiveMonitorCubit>().relay;
            if (relay == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l10n.noConnectionToRelay),
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }
            final cubit = context.read<LiveMonitorCubit>();
            final workspaces = cubit.state.snapshot?.workspaces ?? const [];
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => NewChatScreen(
                  relay: relay,
                  workspacePath: group.workspacePath,
                  workspaceLabel: group.displayLabel,
                  workspaceKind: group.kind,
                  workspaces: workspaces,
                  onCreated: cubit.refresh,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(6),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.border),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.add,
              size: 14,
              color: colors.foreground,
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.isActive,
    required this.sortBy,
    required this.showWorkspace,
    this.asCard = false,
  });

  final RemoteTask task;
  final bool isActive;
  final TaskSortBy sortBy;
  final bool showWorkspace;
  final bool asCard;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final title = task.title.isEmpty ? l10n.untitledTask : task.title;
    final age = compactAgeLabel(l10n, taskSortTime(task, sortBy));
    final workspace = _workspaceDisplayName(task);

    return Padding(
      padding: asCard ? const EdgeInsets.only(bottom: 4) : EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openChat(context, task),
          onLongPress: () => _showTaskOpenMenu(context, task),
          borderRadius: BorderRadius.circular(8),
          hoverColor: colors.surfaceHover,
          splashColor: colors.surfaceHover,
          child: Container(
            constraints: BoxConstraints(minHeight: asCard ? 56 : 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: asCard
                  ? colors.card
                  : (isActive ? colors.surfaceHover : Colors.transparent),
              borderRadius: BorderRadius.circular(8),
              border: asCard ? Border.all(color: colors.border) : null,
            ),
            child: Row(
              children: [
                // Empty leading slot matching web `size-4` spacer.
                const SizedBox(width: 16, height: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.foreground,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (showWorkspace)
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                workspace,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colors.foregroundSubtle,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            Text(
                              ' · ',
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.foregroundSubtle,
                                height: 1.35,
                              ),
                            ),
                            Text(
                              age,
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.foregroundSubtle,
                                height: 1.35,
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          age,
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
                _TaskStatusBadge(status: task.status),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TimelineBucketSection extends StatelessWidget {
  const _TimelineBucketSection({
    required this.bucket,
    required this.activeTaskId,
    required this.sortBy,
  });

  final TimelineBucket bucket;
  final String? activeTaskId;
  final TaskSortBy sortBy;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text(
            _timelineBucketLabel(l10n, bucket.kind),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: colors.foregroundSubtle,
              height: 1.35,
            ),
          ),
        ),
        for (final task in bucket.tasks)
          _TaskRow(
            task: task,
            isActive: task.taskId == activeTaskId,
            sortBy: sortBy,
            showWorkspace: true,
            asCard: true,
          ),
      ],
    );
  }
}

String _workspaceDisplayName(RemoteTask task) {
  final label = task.workspaceLabel.trim();
  if (label.isNotEmpty) return label;
  final trimmed = task.workspacePath.replaceAll(RegExp(r'/+$'), '');
  final slash = trimmed.lastIndexOf('/');
  final base = slash >= 0 ? trimmed.substring(slash + 1) : trimmed;
  return base.isEmpty ? task.workspacePath : base;
}

String _timelineBucketLabel(
  AppLocalizations l10n,
  TimelineBucketKind kind,
) {
  return switch (kind) {
    TimelineBucketKind.today => l10n.timelineToday,
    TimelineBucketKind.yesterday => l10n.timelineYesterday,
    TimelineBucketKind.lastWeek => l10n.timelineLastWeek,
    TimelineBucketKind.earlierThisMonth => l10n.timelineEarlierThisMonth,
    TimelineBucketKind.older => l10n.timelineOlder,
  };
}

class _TaskStatusBadge extends StatelessWidget {
  const _TaskStatusBadge({required this.status});

  final TaskStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final (Color bg, Color fg, Color border, IconData icon, String label) =
        switch (status) {
      TaskStatus.completed => (
          colors.success,
          colors.successForeground,
          colors.successBorder,
          Icons.check_circle_outline,
          l10n.taskStatusDone,
        ),
      TaskStatus.error => (
          colors.destructive,
          colors.destructiveForeground,
          colors.destructiveBorder,
          Icons.error_outline,
          l10n.taskStatusError,
        ),
      TaskStatus.running => (
          colors.running,
          colors.runningForeground,
          colors.runningBorder,
          Icons.autorenew_rounded,
          l10n.taskStatusRunning,
        ),
      TaskStatus.unknown => (
          colors.surface,
          colors.foregroundSubtle,
          colors.border,
          Icons.circle_outlined,
          l10n.taskStatusIdle,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              height: 1.0,
              color: fg,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Long-press menu: open the task in native chat or in the WebView workspace.
void _showTaskOpenMenu(BuildContext context, RemoteTask task) {
  final l10n = AppLocalizations.of(context);
  showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline_rounded),
            title: Text(l10n.openWebInterface == ''
                ? l10n.taskChatTitle
                : l10n.taskChatTitle),
            subtitle: Text(task.title.isEmpty ? l10n.untitledTask : task.title),
            onTap: () {
              Navigator.of(sheetContext).pop();
              _openChat(context, task);
            },
          ),
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: Text(l10n.openWebInterface),
            subtitle: Text(task.workspaceLabel.isNotEmpty
                ? task.workspaceLabel
                : task.workspacePath),
            onTap: () {
              Navigator.of(sheetContext).pop();
              _openTaskInWebView(context, task);
            },
          ),
        ],
      ),
    ),
  );
}

void _openTaskInWebView(BuildContext context, RemoteTask task) {
  final cubit = context.read<LiveMonitorCubit>();
  final workspaceKey = task.workspaceKind == 'local'
      ? task.workspacePath
      : (_workspaceIdentityFor(task, cubit.state.snapshot) ?? task.workspacePath);
  final url = Uri.parse(cubit.session.url)
      .replace(queryParameters: {
        ...Uri.parse(cubit.session.url).queryParameters,
        'workspace': workspaceKey,
        'taskId': task.taskId,
      })
      .toString();
  final session = cubit.session.copyWith(url: url);
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ViewerScreen(session: session)),
  );
}

void _openChat(BuildContext context, RemoteTask task) {
  final cubit = context.read<LiveMonitorCubit>();
  final relay = cubit.relay;
  if (relay == null) return;
  final snapshot = cubit.state.snapshot;
  final identity = _workspaceIdentityFor(task, snapshot);
  final workspaces = snapshot?.workspaces ?? const [];
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChatScreen(
        relay: relay,
        task: task,
        workspaceIdentity: identity,
        workspaces: workspaces,
      ),
    ),
  );
}

String? _workspaceIdentityFor(
  RemoteTask task,
  WorkspaceListSnapshot? snapshot,
) {
  final workspaces = snapshot?.workspaces ?? const [];
  for (final ws in workspaces) {
    if (ws.workspacePath == task.workspacePath) {
      final identity = ws.workspaceIdentity?.trim();
      if (identity != null && identity.isNotEmpty) return identity;
    }
  }
  return null;
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: colors.foregroundSubtle),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: colors.foregroundSubtle,
                height: 1.45,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TokenRefreshPrompt extends StatelessWidget {
  const _TokenRefreshPrompt({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onRefresh,
  });

  final String title;
  final String body;
  final String actionLabel;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.vpn_key_rounded, size: 44, color: colors.warning),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: colors.foregroundSubtle,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(actionLabel),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.read<LiveMonitorCubit>().reconnect(),
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}
