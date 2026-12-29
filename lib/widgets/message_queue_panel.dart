import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/zai_colors.dart';

/// One queued follow-up message shown in the composer queue panel.
class QueuedMessage {
  const QueuedMessage({
    required this.queueItemId,
    required this.text,
    this.delivery,
  });

  final String queueItemId;
  final String text;
  final String? delivery;
}

/// Composer queue panel mirroring web `Uyn` (followupMode=queue):
/// shows queued messages with Run now / Edit / Remove actions, plus a
/// confirmation bar to clear or keep the queue before sending.
class MessageQueuePanel extends StatelessWidget {
  const MessageQueuePanel({
    super.key,
    required this.items,
    required this.confirming,
    required this.onRunNow,
    required this.onEdit,
    required this.onRemove,
    required this.onClearAndSend,
    required this.onKeepAndSend,
    required this.onCancelConfirm,
  });

  final List<QueuedMessage> items;
  final bool confirming;
  final ValueChanged<String> onRunNow;
  final ValueChanged<QueuedMessage> onEdit;
  final ValueChanged<String> onRemove;
  final VoidCallback onClearAndSend;
  final VoidCallback onKeepAndSend;
  final VoidCallback onCancelConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    if (items.isEmpty && !confirming) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      decoration: BoxDecoration(
        color: colors.header,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: Text(
              '${l10n.chatQueueTitle} (${items.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.foregroundSubtle,
              ),
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
              child: Text(
                l10n.chatQueueEmpty,
                style: TextStyle(fontSize: 12, color: colors.foregroundSubtlest),
              ),
            ),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: colors.foreground),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.chatQueueRunNow,
                    icon: Icon(Icons.play_arrow_rounded,
                        size: 16, color: colors.primary),
                    onPressed: () => onRunNow(item.queueItemId),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.chatQueueEdit,
                    icon: Icon(Icons.edit_outlined,
                        size: 15, color: colors.foregroundSubtle),
                    onPressed: () => onEdit(item),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.chatQueueDelete,
                    icon: Icon(Icons.close_rounded,
                        size: 15, color: colors.destructive),
                    onPressed: () => onRemove(item.queueItemId),
                  ),
                ],
              ),
            ),
          if (confirming) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton(
                    onPressed: onCancelConfirm,
                    child: Text(l10n.cancel),
                  ),
                  TextButton(
                    onPressed: onKeepAndSend,
                    child: Text(l10n.chatQueueKeepAndSend),
                  ),
                  FilledButton(
                    onPressed: onClearAndSend,
                    child: Text(l10n.chatQueueClearAndSend),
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
