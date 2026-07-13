import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/zai_colors.dart';
import 'lucide_icon.dart';

/// Session overflow menu items (web: workspace header ⋯ menu).
enum ChatTaskMenuAction {
  pinTask,
  renameTask,
  archiveTask,
  markAsUnread,
  copyPath,
  copyTaskPath,
  copyLogPath,
  copySessionId,
  viewModelTrajectory,
  reportIssue,
}

/// Three-dot task menu matching the web remote session actions dropdown.
class ChatTaskMenu extends StatelessWidget {
  const ChatTaskMenu({
    super.key,
    required this.pinned,
    required this.bridgeReady,
    required this.taskPathLoading,
    required this.logPathLoading,
    required this.taskPath,
    required this.logPath,
    required this.onAction,
  });

  final bool pinned;
  final bool bridgeReady;
  final bool taskPathLoading;
  final bool logPathLoading;
  final String? taskPath;
  final String? logPath;
  final ValueChanged<ChatTaskMenuAction> onAction;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final disabled = !bridgeReady;

    return PopupMenuButton<ChatTaskMenuAction>(
      padding: EdgeInsets.zero,
      tooltip: l10n.sessionActionsTooltip,
      offset: const Offset(0, 8),
      color: colors.menu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      constraints: const BoxConstraints(minWidth: 192),
      onSelected: onAction,
      itemBuilder: (context) => [
        _item(
          context,
          value: ChatTaskMenuAction.pinTask,
          label: pinned ? l10n.unpinTask : l10n.pinTask,
          enabled: !disabled,
        ),
        _item(
          context,
          value: ChatTaskMenuAction.renameTask,
          label: l10n.renameTask,
          enabled: !disabled,
        ),
        _item(
          context,
          value: ChatTaskMenuAction.archiveTask,
          label: l10n.archiveTask,
          enabled: !disabled,
        ),
        _item(
          context,
          value: ChatTaskMenuAction.markAsUnread,
          label: l10n.markAsUnread,
          enabled: !disabled,
        ),
        const PopupMenuDivider(height: 8),
        _item(
          context,
          value: ChatTaskMenuAction.copyPath,
          label: l10n.copyPath,
        ),
        _item(
          context,
          value: ChatTaskMenuAction.copyTaskPath,
          label: l10n.copyTaskPath,
          enabled: !disabled && !taskPathLoading && taskPath != null,
        ),
        _item(
          context,
          value: ChatTaskMenuAction.copyLogPath,
          label: l10n.copyLogPath,
          enabled: !disabled && !logPathLoading && logPath != null,
        ),
        _item(
          context,
          value: ChatTaskMenuAction.copySessionId,
          label: l10n.copySessionId,
        ),
        const PopupMenuDivider(height: 8),
        _item(
          context,
          value: ChatTaskMenuAction.viewModelTrajectory,
          label: l10n.viewModelTrajectory,
          enabled: !disabled,
        ),
        const PopupMenuDivider(height: 8),
        _item(
          context,
          value: ChatTaskMenuAction.reportIssue,
          label: l10n.reportIssue,
          enabled: !disabled,
        ),
      ],
      child: SizedBox(
        width: 28,
        height: 28,
        child: Center(
          child: LucideIcon(
            LucideIconKind.ellipsis,
            size: 16,
            color: colors.foreground,
          ),
        ),
      ),
    );
  }

  PopupMenuItem<ChatTaskMenuAction> _item(
    BuildContext context, {
    required ChatTaskMenuAction value,
    required String label,
    bool enabled = true,
  }) {
    final colors = ZaiColors.of(context);
    return PopupMenuItem(
      value: value,
      enabled: enabled,
      height: 32,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          height: 1.35,
          color: enabled ? colors.foreground : colors.foregroundSubtlest,
        ),
      ),
    );
  }
}
