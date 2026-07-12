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

    final tasks = state.sortedTasks;
    if (tasks.isEmpty) {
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
        itemCount: tasks.length,
        itemBuilder: (context, index) {
          final task = tasks[index];
          return _TaskTile(task: task, isActive: task.taskId == activeId);
        },
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.isActive});

  final RemoteTask task;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = task.title.isEmpty ? '(без названия)' : task.title;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      color: isActive ? theme.colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: () => _openChat(context),
        child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StatusDot(status: task.status),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isActive) ...[
                  const SizedBox(width: 6),
                  const _ActiveChip(),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.folder_outlined,
                    size: 14, color: theme.colorScheme.outline),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    task.workspaceLabel.isEmpty
                        ? task.workspacePath
                        : task.workspaceLabel,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.outline),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  timeAgoRu(task.updatedAt ?? task.createdAt),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }

  void _openChat(BuildContext context) {
    final relay = context.read<LiveMonitorCubit>().relay;
    if (relay == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(relay: relay, task: task),
      ),
    );
  }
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
