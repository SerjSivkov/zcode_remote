import 'package:flutter/material.dart';

import '../models/zcode_session.dart';
import '../utils/time_ago.dart';

/// A single saved session in the list. Tapping opens the viewer; the overflow
/// menu exposes refresh-hint, rename, copy, share and delete.
class SessionCard extends StatelessWidget {
  const SessionCard({
    super.key,
    required this.session,
    required this.onOpen,
    required this.onLive,
    required this.onRename,
    required this.onCopy,
    required this.onShare,
    required this.onDelete,
  });

  final ZcodeSession session;
  final VoidCallback onOpen;
  final VoidCallback onLive;
  final VoidCallback onRename;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expired = session.isLikelyExpired;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: onLive,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DeviceAvatar(name: session.deviceName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            session.displayName,
                            style: theme.textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (session.appVersion.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text('v${session.appVersion}',
                              style: theme.textTheme.labelSmall),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'sid ${session.shortSid}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _MetaLine(
                          icon: Icons.visibility_outlined,
                          text: 'открыта ${timeAgoRu(session.lastOpenedAt)}',
                        ),
                        if (expired)
                          _ExpiredBadge(theme: theme)
                        else if (session.issuedAt != null)
                          _MetaLine(
                            icon: Icons.vpn_key_outlined,
                            text: 'токен ${timeAgoRu(session.issuedAt)}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              _SessionMenu(
                onOpen: onOpen,
                onRename: onRename,
                onCopy: onCopy,
                onShare: onShare,
                onDelete: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceAvatar extends StatelessWidget {
  const _DeviceAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lower = name.toLowerCase();
    final IconData icon;
    if (lower.contains('macbook') ||
        lower.contains('mac') ||
        lower.contains('laptop')) {
      icon = Icons.laptop_mac_rounded;
    } else if (lower.contains('iphone') ||
        lower.contains('phone') ||
        lower.contains('android')) {
      icon = Icons.smartphone_rounded;
    } else if (lower.contains('ipad') || lower.contains('tablet')) {
      icon = Icons.tablet_mac_rounded;
    } else {
      icon = Icons.devices_rounded;
    }

    return CircleAvatar(
      radius: 22,
      backgroundColor: theme.colorScheme.primaryContainer,
      child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: theme.colorScheme.outline),
        const SizedBox(width: 4),
        Text(text,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline)),
      ],
    );
  }
}

class _ExpiredBadge extends StatelessWidget {
  const _ExpiredBadge({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded,
              size: 13, color: theme.colorScheme.onErrorContainer),
          const SizedBox(width: 4),
          Text(
            'токен мог истечь',
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.onErrorContainer),
          ),
        ],
      ),
    );
  }
}

enum _SessionAction { openWeb, rename, copy, share, delete }

class _SessionMenu extends StatelessWidget {
  const _SessionMenu({
    required this.onOpen,
    required this.onRename,
    required this.onCopy,
    required this.onShare,
    required this.onDelete,
  });

  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_SessionAction>(
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (action) {
        switch (action) {
          case _SessionAction.openWeb:
            onOpen();
          case _SessionAction.rename:
            onRename();
          case _SessionAction.copy:
            onCopy();
          case _SessionAction.share:
            onShare();
          case _SessionAction.delete:
            onDelete();
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: _SessionAction.openWeb,
          child: ListTile(
            leading: Icon(Icons.public_rounded),
            title: Text('Открыть веб-интерфейс'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: _SessionAction.rename,
          child: ListTile(
            leading: Icon(Icons.edit_outlined),
            title: Text('Переименовать'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: _SessionAction.copy,
          child: ListTile(
            leading: Icon(Icons.copy_rounded),
            title: Text('Копировать ссылку'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: _SessionAction.share,
          child: ListTile(
            leading: Icon(Icons.ios_share_rounded),
            title: Text('Поделиться'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: _SessionAction.delete,
          child: ListTile(
            leading: Icon(Icons.delete_outline_rounded),
            title: Text('Удалить'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }
}
