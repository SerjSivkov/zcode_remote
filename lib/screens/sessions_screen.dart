import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../cubit/sessions_cubit.dart';
import '../models/zcode_session.dart';
import '../utils/update_checker.dart';
import '../widgets/add_session_sheet.dart';
import '../widgets/session_card.dart';
import '../widgets/update_dialog.dart';
import 'live_monitor_screen.dart';
import 'viewer_screen.dart';

/// Home screen: the list of saved zcode sessions with add/manage actions.
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ZCode Remote'),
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

  Future<void> _showAbout(BuildContext context) async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (!context.mounted) return;
    final theme = Theme.of(context);
    final version = '${packageInfo.version}+${packageInfo.buildNumber}';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('О приложении'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('ZCode Remote', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Версия $version', style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              const Text(
                'Удобный просмотр сессий zcode, транслируемых с устройства. '
                'Сессия открывается во встроенном браузере с масштабом, '
                'полноэкранным режимом и обновлением.',
              ),
              const SizedBox(height: 16),
              _AboutLink(
                icon: Icons.system_update_alt_rounded,
                label: 'Проверить обновления',
                onTap: () => _checkUpdate(context),
              ),
              const SizedBox(height: 8),
              const _ExpandableSection(
                icon: Icons.description_outlined,
                title: 'Лицензия',
                body: 'MIT License\n'
                    'Copyright (c) 2026 SerjSivkov\n\n'
                    'Permission is hereby granted, free of charge, to any person '
                    'obtaining a copy of this software and associated '
                    'documentation files (the "Software"), to deal in the Software '
                    'without restriction, including without limitation the rights '
                    'to use, copy, modify, merge, publish, distribute, sublicense, '
                    'and/or sell copies of the Software, and to permit persons to '
                    'whom the Software is furnished to do so, subject to the '
                    'following conditions:\n\n'
                    'The above copyright notice and this permission notice shall be '
                    'included in all copies or substantial portions of the Software.\n\n'
                    'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, '
                    'EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES '
                    'OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND '
                    'NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT '
                    'HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, '
                    'WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING '
                    'FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR '
                    'OTHER DEALINGS IN THE SOFTWARE.',
              ),
              const SizedBox(height: 8),
              const _ExpandableSection(
                icon: Icons.gavel_outlined,
                title: 'Условия эксплуатации',
                body: 'Проект создан для удобного просмотра собственных сессий zcode. '
                    'Ссылка даёт полный доступ к удалённому управлению устройством — '
                    'не передавайте её третьим лицам и не добавляйте чужие ссылки. '
                    'Автор не несёт ответственности за использование приложения.',
              ),
              const SizedBox(height: 8),
              _AboutLink(
                icon: Icons.library_books_outlined,
                label: 'Лицензия открытого ПО',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'ZCode Remote',
                  applicationVersion: version,
                ),
              ),
              const SizedBox(height: 8),
              const _AboutLink(
                icon: Icons.code_rounded,
                label: 'Проект на GitHub',
                url: 'https://github.com/SerjSivkov/zcode_remote',
              ),
              const SizedBox(height: 8),
              const _AboutLink(
                icon: Icons.favorite_outline_rounded,
                label: 'Пожертвовать',
                url: 'https://pay.cloudtips.ru/p/e57334e4',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  Future<void> _checkUpdate(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Проверка обновлений…'),
          ],
        ),
      ),
    );

    final prefs = await SharedPreferences.getInstance();
    final result = await checkForUpdateWithCache(prefs, ignoreCache: true);
    if (!context.mounted) return;
    Navigator.of(context).pop();

    if (result.hasError) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Не удалось проверить обновления')),
      );
      return;
    }

    if (result.info == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Установлена последняя версия')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => UpdateDialog(update: result.info!),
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
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Icon(widget.icon,
                    size: 20, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                Icon(
                  _expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 20,
                  color: theme.colorScheme.outline,
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 4),
            child: Text(
              widget.body,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
          ),
        ],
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
    return InkWell(
      onTap: onTap ?? _openUrl,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
            ),
            Icon(
              Icons.open_in_new_rounded,
              size: 16,
              color: Theme.of(context).colorScheme.outline,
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
