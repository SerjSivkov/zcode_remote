import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../cubit/sessions_cubit.dart';
import '../models/zcode_session.dart';
import '../theme/theme_controller.dart';
import '../theme/zai_colors.dart';
import '../utils/update_checker.dart';
import '../widgets/add_session_sheet.dart';
import '../widgets/session_card.dart';
import '../widgets/update_dialog.dart';
import 'live_monitor_screen.dart';
import 'viewer_screen.dart';

/// Home screen: the list of saved zcode sessions with add/manage actions.
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addSession(context),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Add session'),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SessionsHeader(
              onAbout: () => _showAbout(context),
              themeController: themeController,
            ),
            Expanded(
              child: BlocBuilder<SessionsCubit, SessionsState>(
                builder: (context, state) {
                  if (state.isEmpty) {
                    return _EmptyState(onAdd: () => _addSession(context));
                  }
                  return RefreshIndicator(
                    color: colors.foreground,
                    backgroundColor: colors.card,
                    onRefresh: () async =>
                        context.read<SessionsCubit>().loadSessions(),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                      children: [
                        const _InfoBanner(),
                        const SizedBox(height: 16),
                        _SectionHeader(count: state.sessions.length),
                        const SizedBox(height: 12),
                        for (var i = 0; i < state.sessions.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          SessionCard(
                            session: state.sessions[i],
                            onOpen: () => _open(context, state.sessions[i]),
                            onLive: () =>
                                _openLive(context, state.sessions[i]),
                            onRename: () =>
                                _rename(context, state.sessions[i]),
                            onCopy: () => _copy(context, state.sessions[i]),
                            onShare: () => _share(state.sessions[i]),
                            onDelete: () =>
                                _confirmDelete(context, state.sessions[i]),
                          ),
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

  Future<void> _addSession(BuildContext context) async {
    final cubit = context.read<SessionsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final raw = await AddSessionSheet.show(context);
    if (raw == null) return;

    final outcome = await cubit.addOrRefreshFromLink(raw);
    final text = switch (outcome) {
      AddOutcome.added => 'Session added',
      AddOutcome.refreshed => 'Session token refreshed',
      AddOutcome.invalid => 'Could not parse the link',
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
        title: const Text('Session name'),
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
            child: const Text('Reset'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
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
      const SnackBar(content: Text('Link copied')),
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
      builder: (context) {
        final colors = ZaiColors.of(context);
        return AlertDialog(
          title: const Text('Delete session?'),
          content: Text(
            'Session «${session.displayName}» will be removed from the list. '
            'This does not affect the session on the device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.destructive,
                foregroundColor: colors.destructiveForeground,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) await cubit.delete(session.sid);
  }

  Future<void> _showAbout(BuildContext context) async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (!context.mounted) return;
    final version = '${packageInfo.version}+${packageInfo.buildNumber}';
    showDialog(
      context: context,
      builder: (context) {
        final colors = ZaiColors.of(context);
        return AlertDialog(
          title: const Text('About'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ZCode Remote',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Version $version',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtle,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Convenient viewer for zcode sessions streamed from a device. '
                  'Open a session in the built-in browser with zoom, fullscreen, '
                  'and refresh — or use the native Live monitor.',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtle,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                _AboutLink(
                  icon: Icons.system_update_alt_rounded,
                  label: 'Check for updates',
                  onTap: () => _checkUpdate(context),
                ),
                const SizedBox(height: 8),
                const _ExpandableSection(
                  icon: Icons.description_outlined,
                  title: 'License',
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
                  title: 'Terms of use',
                  body: 'This project is for conveniently viewing your own zcode '
                      'sessions. The link grants full remote-control access — do not '
                      'share it with third parties or add someone else\'s links. '
                      'The author is not responsible for how the app is used.',
                ),
                const SizedBox(height: 8),
                _AboutLink(
                  icon: Icons.library_books_outlined,
                  label: 'Open-source licenses',
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'ZCode Remote',
                    applicationVersion: version,
                  ),
                ),
                const SizedBox(height: 8),
                const _AboutLink(
                  icon: Icons.code_rounded,
                  label: 'GitHub project',
                  url: 'https://github.com/SerjSivkov/zcode_remote',
                ),
                const SizedBox(height: 8),
                const _AboutLink(
                  icon: Icons.favorite_outline_rounded,
                  label: 'Donate',
                  url: 'https://pay.cloudtips.ru/p/e57334e4',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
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
              const Text('Checking for updates…'),
            ],
          ),
        );
      },
    );

    final prefs = await SharedPreferences.getInstance();
    final result = await checkForUpdateWithCache(prefs, ignoreCache: true);
    if (!context.mounted) return;
    Navigator.of(context).pop();

    if (result.hasError) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not check for updates')),
      );
      return;
    }

    if (result.info == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('You have the latest version')),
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
  });

  final VoidCallback onAbout;
  final ThemeController themeController;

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
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ZCode Remote',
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
                  'Saved remote sessions',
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
                _ThemeMenuButton(themeController: themeController),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'About',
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

class _ThemeMenuButton extends StatelessWidget {
  const _ThemeMenuButton({required this.themeController});

  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        final preference = themeController.preference;
        return PopupMenuButton<String>(
          tooltip: 'Choose theme',
          offset: const Offset(0, 8),
          padding: EdgeInsets.zero,
          splashRadius: 12,
          constraints: const BoxConstraints(minWidth: 192),
          position: PopupMenuPosition.under,
          itemBuilder: (context) => [
            _themeMenuItem(
              label: 'System default',
              selected: preference == ThemePreference.system,
              colors: colors,
            ),
            _themeMenuItem(
              label: 'Dark theme',
              selected: preference == ThemePreference.dark,
              colors: colors,
            ),
            _themeMenuItem(
              label: 'Light theme',
              selected: preference == ThemePreference.light,
              colors: colors,
            ),
          ],
          onSelected: (value) {
            themeController.setPreference(switch (value) {
              'system' => ThemePreference.system,
              'dark' => ThemePreference.dark,
              'light' => ThemePreference.light,
              _ => ThemePreference.system,
            });
          },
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

  PopupMenuItem<String> _themeMenuItem({
    required String label,
    required bool selected,
    required ZaiColors colors,
  }) {
    return PopupMenuItem<String>(
      value: switch (label) {
        'System default' => 'system',
        'Dark theme' => 'dark',
        'Light theme' => 'light',
        _ => 'system',
      },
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
        'Paste a zcode remote link from your desktop to monitor workspaces '
        'and tasks. If the QR code or token expires, copy a fresh link and '
        'add it again.',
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
    final colors = ZaiColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sessions on this device',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: colors.foreground,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$count sessions',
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
          'No saved sessions',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: colors.foreground,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Copy a broadcast link from zcode on your desktop and paste it here.',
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
            label: const Text('Add session'),
          ),
        ),
      ],
    );
  }
}
