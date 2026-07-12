import 'package:flutter/material.dart';

import '../models/zcode_session.dart';
import '../theme/zai_colors.dart';
import '../utils/updated_label.dart';

/// A single saved session card — layout matches workspace cards on Live.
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
    final colors = ZaiColors.of(context);
    final expired = session.isLikelyExpired;

    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onLive,
          borderRadius: BorderRadius.circular(8),
          hoverColor: colors.surfaceHover,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              children: [
                _DeviceIcon(name: session.deviceName),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              session.displayName,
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
                          if (session.appVersion.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            _PillBadge(label: 'v${session.appVersion}'),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'sid ${session.shortSid}',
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
                        'Opened ${compactAgeLabel(session.lastOpenedAt)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.foregroundSubtle,
                          height: 1.35,
                        ),
                      ),
                      if (expired) ...[
                        const SizedBox(height: 6),
                        const _ExpiredBadge(),
                      ] else if (session.issuedAt != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Token ${compactAgeLabel(session.issuedAt)}',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.foregroundSubtle,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: colors.foregroundSubtle,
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
      ),
    );
  }
}

class _DeviceIcon extends StatelessWidget {
  const _DeviceIcon({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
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

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 16, color: colors.foregroundSubtle),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label});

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

class _ExpiredBadge extends StatelessWidget {
  const _ExpiredBadge();

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.destructive,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.destructiveBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            size: 12,
            color: colors.destructiveForeground,
          ),
          const SizedBox(width: 4),
          Text(
            'Token may be expired',
            style: TextStyle(
              fontSize: 11,
              height: 1.0,
              color: colors.destructiveForeground,
              fontWeight: FontWeight.w500,
            ),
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
    final colors = ZaiColors.of(context);
    return PopupMenuButton<_SessionAction>(
      tooltip: 'Session actions',
      padding: EdgeInsets.zero,
      iconSize: 18,
      icon: Icon(
        Icons.more_vert_rounded,
        size: 18,
        color: colors.foreground,
      ),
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
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: _SessionAction.openWeb,
          height: 36,
          child: Text('Open web interface'),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: _SessionAction.rename,
          height: 36,
          child: Text('Rename'),
        ),
        const PopupMenuItem(
          value: _SessionAction.copy,
          height: 36,
          child: Text('Copy link'),
        ),
        const PopupMenuItem(
          value: _SessionAction.share,
          height: 36,
          child: Text('Share'),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: _SessionAction.delete,
          height: 36,
          child: Text(
            'Delete',
            style: TextStyle(color: colors.destructive),
          ),
        ),
      ],
    );
  }
}
