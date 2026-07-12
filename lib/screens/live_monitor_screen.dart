import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/zcode_session.dart';
import '../relay/live_monitor_cubit.dart';
import '../relay/models/remote_task.dart';
import '../relay/relay_client.dart';
import '../theme/zai_colors.dart';
import '../utils/updated_label.dart';
import 'chat_screen.dart';

/// Native live monitor for a session — layout and styles mirror the zcode
/// web remote-control workspaces page.
class LiveMonitorScreen extends StatelessWidget {
  const LiveMonitorScreen({super.key, required this.session});

  final ZcodeSession session;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LiveMonitorCubit(session)..start(),
      child: _LiveMonitorView(session: session),
    );
  }
}

class _LiveMonitorView extends StatefulWidget {
  const _LiveMonitorView({required this.session});

  final ZcodeSession session;

  @override
  State<_LiveMonitorView> createState() => _LiveMonitorViewState();
}

class _LiveMonitorViewState extends State<_LiveMonitorView> {
  final Map<String, bool> _expanded = {};
  bool _collapseAll = false;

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
            _RemoteHeader(deviceName: widget.session.displayName),
            Expanded(
              child: BlocBuilder<LiveMonitorCubit, LiveMonitorState>(
                builder: (context, state) {
                  return _RemoteBody(
                    state: state,
                    isExpanded: _isExpanded,
                    onToggle: _setExpanded,
                    onCollapseAll: _collapseAllWorkspaces,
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
  const _RemoteHeader({required this.deviceName});

  final String deviceName;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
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
            tooltip: 'Back',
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
                      const TextSpan(text: 'ZCode remote control'),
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
                const _ConnectionSubtitle(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionSubtitle extends StatelessWidget {
  const _ConnectionSubtitle();

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return BlocBuilder<LiveMonitorCubit, LiveMonitorState>(
      buildWhen: (a, b) => a.relayState != b.relayState,
      builder: (context, state) {
        final label = switch (state.relayState) {
          RelayState.idle => 'Waiting…',
          RelayState.connecting => 'Connecting…',
          RelayState.authenticating => 'Authenticating…',
          RelayState.waiting => 'Desktop offline',
          RelayState.paired => 'Connected to this desktop window',
          RelayState.failed => 'Connection lost',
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
    required this.state,
    required this.isExpanded,
    required this.onToggle,
    required this.onCollapseAll,
  });

  final LiveMonitorState state;
  final bool Function(WorkspaceGroup group, int index, String? activeId)
      isExpanded;
  final void Function(String path, bool value) onToggle;
  final VoidCallback onCollapseAll;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    if (state.relayState == RelayState.failed && !state.hasData) {
      return _StatusMessage(
        icon: Icons.cloud_off_rounded,
        text: state.error ?? 'No connection to the relay.',
        actionLabel: 'Reconnect',
        onAction: () => context.read<LiveMonitorCubit>().reconnect(),
      );
    }

    if (!state.hasData) {
      if (state.relayState == RelayState.waiting) {
        return const _StatusMessage(
          icon: Icons.desktop_access_disabled_rounded,
          text:
              'Device is on the relay, but the desktop is offline. Data will '
              'appear when zcode on the device is online.',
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

    final groups = state.groupedWorkspaces;
    final activeId = state.snapshot?.activeTaskId;
    final taskCount = state.snapshot?.tasks.length ?? 0;

    return RefreshIndicator(
      color: colors.foreground,
      backgroundColor: colors.card,
      onRefresh: () async => context.read<LiveMonitorCubit>().refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          const _InfoBanner(),
          const SizedBox(height: 16),
          _SectionHeader(
            workspaceCount: groups.length,
            taskCount: taskCount,
            onCollapseAll: onCollapseAll,
            onRefresh: () => context.read<LiveMonitorCubit>().refresh(),
          ),
          const SizedBox(height: 12),
          if (groups.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: _StatusMessage(
                icon: Icons.inbox_rounded,
                text: 'No workspaces or tasks on this device.',
              ),
            )
          else
            for (var i = 0; i < groups.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _WorkspaceCard(
                group: groups[i],
                activeTaskId: activeId,
                expanded: isExpanded(groups[i], i, activeId),
                onToggle: (v) => onToggle(groups[i].workspacePath, v),
              ),
            ],
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner();

  @override
  Widget build(BuildContext context) {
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
        'This connection can view the projects, tasks, and sessions currently '
        'open on this device. If the QR code expires, return to desktop and '
        'connect again.',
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
    required this.onCollapseAll,
    required this.onRefresh,
  });

  final int workspaceCount;
  final int taskCount;
  final VoidCallback onCollapseAll;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Workspaces and tasks on this device',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colors.foreground,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$workspaceCount workspaces · $taskCount tasks',
                style: TextStyle(
                  fontSize: 13,
                  color: colors.foregroundSubtle,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        _GhostIconButton(
          tooltip: 'Collapse all workspaces',
          icon: Icons.keyboard_double_arrow_up_rounded,
          onPressed: onCollapseAll,
        ),
        _GhostIconButton(
          tooltip: 'Organize tasks',
          icon: Icons.tune_rounded,
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Task organization coming soon.'),
                duration: Duration(seconds: 2),
              ),
            );
          },
        ),
        _GhostIconButton(
          tooltip: 'Refresh workspaces and tasks',
          icon: Icons.refresh_rounded,
          onPressed: onRefresh,
        ),
      ],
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
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 24, height: 24),
      icon: Icon(icon, size: 14, color: colors.foreground),
    );
  }
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({
    required this.group,
    required this.activeTaskId,
    required this.expanded,
    required this.onToggle,
  });

  final WorkspaceGroup group;
  final String? activeTaskId;
  final bool expanded;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final kind = group.kind.trim();
    final kindLabel = kind.isEmpty
        ? 'Local'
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
                                updatedLabel(group.updatedAt),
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
                              '${group.taskCount} tasks',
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
                const _NewChatButton(),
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
                    'No tasks in this workspace.',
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
  const _NewChatButton();

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return SizedBox(
      width: 24,
      height: 24,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Creating a new chat is coming soon.'),
                duration: Duration(seconds: 2),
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
  const _TaskRow({required this.task, required this.isActive});

  final RemoteTask task;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final title = task.title.isEmpty ? '(untitled)' : task.title;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openChat(context, task),
        borderRadius: BorderRadius.circular(8),
        hoverColor: colors.surfaceHover,
        splashColor: colors.surfaceHover,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? colors.surfaceHover : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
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
                    Text(
                      compactAgeLabel(task.updatedAt ?? task.createdAt),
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
    );
  }
}

class _TaskStatusBadge extends StatelessWidget {
  const _TaskStatusBadge({required this.status});

  final TaskStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final (Color bg, Color fg, Color border, IconData icon, String label) =
        switch (status) {
      TaskStatus.completed => (
          colors.success,
          colors.successForeground,
          colors.successBorder,
          Icons.check_circle_outline,
          'Done',
        ),
      TaskStatus.error => (
          colors.destructive,
          colors.destructiveForeground,
          colors.destructiveBorder,
          Icons.error_outline,
          'Error',
        ),
      TaskStatus.running => (
          colors.running,
          colors.runningForeground,
          colors.runningBorder,
          Icons.autorenew_rounded,
          'Running',
        ),
      TaskStatus.unknown => (
          colors.surface,
          colors.foregroundSubtle,
          colors.border,
          Icons.circle_outlined,
          'Idle',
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

void _openChat(BuildContext context, RemoteTask task) {
  final relay = context.read<LiveMonitorCubit>().relay;
  if (relay == null) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChatScreen(relay: relay, task: task),
    ),
  );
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
