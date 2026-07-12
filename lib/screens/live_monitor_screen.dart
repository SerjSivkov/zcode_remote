import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/zcode_session.dart';
import '../relay/live_monitor_cubit.dart';
import '../relay/models/remote_task.dart';
import '../relay/relay_client.dart';
import '../utils/time_ago.dart';
import 'chat_screen.dart';

/// Native live monitor for a session: connects to the relay and shows the
/// desktop's tasks with live status, sorted with running tasks first.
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

class _LiveMonitorView extends StatelessWidget {
  const _LiveMonitorView({required this.session});

  final ZcodeSession session;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(session.displayName, style: const TextStyle(fontSize: 16)),
            const _ConnectionSubtitle(),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => context.read<LiveMonitorCubit>().refresh(),
          ),
        ],
      ),
      body: BlocBuilder<LiveMonitorCubit, LiveMonitorState>(
        builder: (context, state) {
          return Column(
            children: [
              _StatusBanner(state: state),
              Expanded(child: _Body(state: state)),
            ],
          );
        },
      ),
    );
  }
}

class _ConnectionSubtitle extends StatelessWidget {
  const _ConnectionSubtitle();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LiveMonitorCubit, LiveMonitorState>(
      buildWhen: (a, b) =>
          a.relayState != b.relayState || a.lastUpdated != b.lastUpdated,
      builder: (context, state) {
        final theme = Theme.of(context);
        final label = switch (state.relayState) {
          RelayState.idle => 'ожидание',
          RelayState.connecting => 'подключение…',
          RelayState.authenticating => 'аутентификация…',
          RelayState.waiting => 'десктоп офлайн',
          RelayState.paired => 'на связи',
          RelayState.failed => 'соединение потеряно',
        };
        return Text(
          state.lastUpdated != null
              ? '$label · обновлено ${timeAgoRu(state.lastUpdated)}'
              : label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        );
      },
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.state});

  final LiveMonitorState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (state.relayState == RelayState.failed) {
      return MaterialBanner(
        backgroundColor: theme.colorScheme.errorContainer,
        content: Text(
          state.error ?? 'Соединение с relay потеряно.',
          style: TextStyle(color: theme.colorScheme.onErrorContainer),
        ),
        leading: Icon(Icons.error_outline_rounded,
            color: theme.colorScheme.onErrorContainer),
        actions: [
          TextButton(
            onPressed: () => context.read<LiveMonitorCubit>().reconnect(),
            child: const Text('Переподключить'),
          ),
        ],
      );
    }

    if (state.relayState == RelayState.waiting) {
      return MaterialBanner(
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        content: const Text(
          'Устройство подключено к relay, но десктоп сейчас офлайн. '
          'Данные появятся, когда zcode на устройстве будет в сети.',
        ),
        leading: const Icon(Icons.desktop_access_disabled_rounded),
        actions: [
          TextButton(
            onPressed: () => context.read<LiveMonitorCubit>().refresh(),
            child: const Text('Проверить'),
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state});

  final LiveMonitorState state;

  @override
  Widget build(BuildContext context) {
    if (!state.hasData) {
      if (state.relayState == RelayState.failed) {
        return const _CenteredHint(
          icon: Icons.cloud_off_rounded,
          text: 'Нет соединения с relay.',
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    final groups = state.groupedWorkspaces;
    if (groups.isEmpty) {
      return const _CenteredHint(
        icon: Icons.inbox_rounded,
        text: 'На устройстве нет задач.',
      );
    }

    final activeId = state.snapshot?.activeTaskId;
    return RefreshIndicator(
      onRefresh: () async => context.read<LiveMonitorCubit>().refresh(),
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return _WorkspaceGroupCard(
            group: group,
            activeTaskId: activeId,
            // Expand the group holding the active task (or the top running
            // group) by default so current work is visible immediately.
            initiallyExpanded:
                group.tasks.any((t) => t.taskId == activeId) ||
                    (index == 0 && group.hasRunning),
          );
        },
      ),
    );
  }
}

/// A collapsible workspace (directory) card: header with folder/label/count
/// and, when expanded, the list of its tasks. Mirrors the desktop web layout.
class _WorkspaceGroupCard extends StatefulWidget {
  const _WorkspaceGroupCard({
    required this.group,
    required this.activeTaskId,
    required this.initiallyExpanded,
  });

  final WorkspaceGroup group;
  final String? activeTaskId;
  final bool initiallyExpanded;

  @override
  State<_WorkspaceGroupCard> createState() => _WorkspaceGroupCardState();
}

class _WorkspaceGroupCardState extends State<_WorkspaceGroupCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final group = widget.group;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              child: Row(
                children: [
                  _FolderIcon(hasRunning: group.hasRunning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                group.displayLabel,
                                style: theme.textTheme.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (group.kind.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              _KindBadge(kind: group.kind),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          group.workspacePath,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.outline,
                            fontFamily: 'monospace',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Обновлено ${timeAgoRu(group.updatedAt)}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: theme.colorScheme.outline),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _tasksLabel(group.taskCount),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.outline),
                  ),
                  Icon(
                    _expanded
                        ? Icons.expand_more_rounded
                        : Icons.chevron_right_rounded,
                    color: theme.colorScheme.outline,
                  ),
                  _NewChatButton(group: group),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(height: 1, color: theme.colorScheme.outlineVariant),
            for (final task in group.tasks)
              _TaskRow(
                task: task,
                isActive: task.taskId == widget.activeTaskId,
              ),
          ],
        ],
      ),
    );
  }
}

/// A single task row inside an expanded workspace group.
class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.isActive});

  final RemoteTask task;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = task.title.isEmpty ? '(без названия)' : task.title;

    return InkWell(
      onTap: () => _openChat(context, task),
      child: Container(
        color: isActive ? theme.colorScheme.primaryContainer : null,
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Row(
          children: [
            _StatusDot(status: task.status),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timeAgoRu(task.updatedAt ?? task.createdAt),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.outline),
                  ),
                ],
              ),
            ),
            if (isActive) ...[
              const SizedBox(width: 6),
              const _ActiveChip(),
            ],
          ],
        ),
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

/// Rounded folder icon; tinted when the workspace has a running task.
class _FolderIcon extends StatelessWidget {
  const _FolderIcon({required this.hasRunning});

  final bool hasRunning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: hasRunning
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(
        Icons.folder_open_rounded,
        size: 18,
        color: hasRunning ? scheme.primary : scheme.outline,
      ),
    );
  }
}

/// Small pill showing the workspace kind (e.g. "Local").
class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = kind.isEmpty
        ? ''
        : kind[0].toUpperCase() + kind.substring(1).toLowerCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall
            ?.copyWith(color: theme.colorScheme.outline),
      ),
    );
  }
}

/// "+" new-chat button. Creating a task needs an outbound RPC method not yet
/// reversed from the desktop bundle, so it's shown with a "coming soon" hint
/// rather than silently doing nothing.
class _NewChatButton extends StatelessWidget {
  const _NewChatButton({required this.group});

  final WorkspaceGroup group;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: 'Новый чат (скоро)',
      icon: const Icon(Icons.add_rounded, size: 20),
      onPressed: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Создание нового чата появится позже.'),
            duration: Duration(seconds: 2),
          ),
        );
      },
    );
  }
}

/// Russian pluralisation for the task count ("1 задача", "2 задачи", …).
String _tasksLabel(int n) {
  final mod100 = n % 100;
  final mod10 = n % 10;
  final String word;
  if (mod100 >= 11 && mod100 <= 14) {
    word = 'задач';
  } else if (mod10 == 1) {
    word = 'задача';
  } else if (mod10 >= 2 && mod10 <= 4) {
    word = 'задачи';
  } else {
    word = 'задач';
  }
  return '$n $word';
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final TaskStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color color, IconData? icon) = switch (status) {
      TaskStatus.running => (Colors.green, null),
      TaskStatus.completed => (scheme.primary, Icons.check_rounded),
      TaskStatus.error => (scheme.error, Icons.close_rounded),
      TaskStatus.unknown => (scheme.outline, null),
    };

    if (status == TaskStatus.running) {
      return SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      );
    }
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: icon == null
          ? null
          : Icon(icon, size: 10, color: Colors.white),
    );
  }
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'активная',
        style: theme.textTheme.labelSmall
            ?.copyWith(color: theme.colorScheme.onPrimary),
      ),
    );
  }
}

class _CenteredHint extends StatelessWidget {
  const _CenteredHint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(text,
                style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
