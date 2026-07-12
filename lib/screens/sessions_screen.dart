import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../cubit/sessions_cubit.dart';
import '../models/zcode_session.dart';
import '../widgets/add_session_sheet.dart';
import '../widgets/session_card.dart';
import 'live_monitor_screen.dart';
import 'viewer_screen.dart';

/// Home screen: the list of saved zcode sessions with add/manage actions.
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('zcode remote'),
        actions: [
          IconButton(
            tooltip: 'О приложении',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => _showAbout(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSession(context),
        icon: const Icon(Icons.add_link_rounded),
        label: const Text('Добавить'),
      ),
      body: BlocBuilder<SessionsCubit, SessionsState>(
        builder: (context, state) {
          if (state.isEmpty) {
            return _EmptyState(onAdd: () => _addSession(context));
          }
          return RefreshIndicator(
            onRefresh: () async =>
                context.read<SessionsCubit>().loadSessions(),
            child: ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 96),
              itemCount: state.sessions.length,
              itemBuilder: (context, index) {
                final session = state.sessions[index];
                return SessionCard(
                  session: session,
                  onOpen: () => _open(context, session),
                  onLive: () => _openLive(context, session),
                  onRename: () => _rename(context, session),
                  onCopy: () => _copy(context, session),
                  onShare: () => _share(session),
                  onDelete: () => _confirmDelete(context, session),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _addSession(BuildContext context) async {
    final cubit = context.read<SessionsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final raw = await AddSessionSheet.show(context);
    if (raw == null) return;

    final outcome = await cubit.addOrRefreshFromLink(raw);
    final text = switch (outcome) {
      AddOutcome.added => 'Сессия добавлена',
      AddOutcome.refreshed => 'Токен сессии обновлён',
      AddOutcome.invalid => 'Не удалось распознать ссылку',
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
      builder: (context) => AlertDialog(
        title: const Text('Название сессии'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: session.deviceName,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: const Text('Сбросить'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    if (label == null) return;
    await cubit.rename(session.sid, label.trim().isEmpty ? null : label.trim());
  }

  Future<void> _copy(BuildContext context, ZcodeSession session) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: session.url));
    messenger.showSnackBar(
      const SnackBar(content: Text('Ссылка скопирована')),
    );
  }

  Future<void> _share(ZcodeSession session) async {
    await SharePlus.instance.share(
      ShareParams(text: session.url, subject: 'zcode: ${session.displayName}'),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, ZcodeSession session) async {
    final cubit = context.read<SessionsCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить сессию?'),
        content: Text(
          'Сессия «${session.displayName}» будет удалена из списка. '
          'Саму сессию на устройстве это не затронет.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true) await cubit.delete(session.sid);
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'zcode remote',
      applicationVersion: '1.0.0',
      children: const [
        Text(
          'Удобный просмотр сессий zcode, транслируемых с устройства. '
          'Сессия открывается во встроенном браузере с масштабом, '
          'полноэкранным режимом и обновлением.\n\n'
          'Ссылки zcode содержат токен доступа с ограниченным сроком жизни. '
          'Когда сессия перестаёт открываться — вставьте свежую ссылку с '
          'тем же sid, токен обновится автоматически.',
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cast_rounded,
                size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Нет сохранённых сессий',
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Скопируйте ссылку трансляции из zcode на устройстве '
              'и вставьте её здесь.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.outline),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Вставить ссылку'),
            ),
          ],
        ),
      ),
    );
  }
}
