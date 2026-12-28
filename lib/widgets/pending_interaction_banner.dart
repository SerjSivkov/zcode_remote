import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../relay/conversation_commands.dart';
import '../theme/zai_colors.dart';

/// Sticky banner + response card for a blocking desktop agent interaction
/// (web `pendingInteractions` / `resolveInteraction`).
///
/// Shows the permission options returned by the desktop, or a free-text form
/// for `userInput` / `elicitation` requests. While pending, the composer stays
/// disabled so the user resolves the interaction first.
class PendingInteractionBanner extends StatefulWidget {
  const PendingInteractionBanner({
    super.key,
    required this.interaction,
    required this.responding,
    required this.onRespond,
    this.onSnooze,
  });

  final PendingInteraction interaction;
  final bool responding;
  final Future<bool> Function(InteractionAnswer answer) onRespond;
  final Future<bool> Function()? onSnooze;

  @override
  State<PendingInteractionBanner> createState() =>
      _PendingInteractionBannerState();
}

class _PendingInteractionBannerState extends State<PendingInteractionBanner> {
  final _freeText = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _freeText.dispose();
    super.dispose();
  }

  Future<void> _submit(InteractionAnswer answer) async {
    if (widget.responding) return;
    setState(() => _error = null);
    try {
      final ok = await widget.onRespond(answer);
      if (!ok && mounted) {
        setState(() => _error = AppLocalizations.of(context)
            .chatPermissionResponseFailed);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final item = widget.interaction;
    final isPermission = item.kind == 'permission';
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.12),
        border: Border(
          top: BorderSide(color: colors.warning.withValues(alpha: 0.4)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.gpp_maybe_rounded,
                  size: 16, color: colors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isPermission
                      ? l10n.chatPermissionRequired
                      : l10n.chatInputRequired,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.foreground,
                  ),
                ),
              ),
              if (widget.onSnooze != null)
                TextButton(
                  onPressed: widget.responding ? null : widget.onSnooze,
                  child: Text(
                    l10n.chatPermissionSnooze,
                    style: TextStyle(fontSize: 12, color: colors.foregroundSubtle),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.displayTitle,
            style: TextStyle(
              fontSize: 13,
              color: colors.foreground,
              height: 1.35,
            ),
          ),
          if (item.summary != null &&
              item.summary != item.displayTitle &&
              item.summary!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.summary!,
              style: TextStyle(
                fontSize: 12,
                color: colors.foregroundSubtle,
                height: 1.35,
              ),
            ),
          ],
          if (item.options.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in item.options)
                  Material(
                    color: _optionColor(option, colors),
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: widget.responding
                          ? null
                          : () => _submit(
                              InteractionAnswer.forOption(
                                item,
                                option,
                                freeText: _freeText.text,
                              ),
                            ),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text(
                          option.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: option.decisionKind.startsWith('reject')
                                ? colors.destructive
                                : colors.primaryForeground,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (item.freeText || item.kind == 'userInput') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _freeText,
              obscureText: item.sensitive,
              enabled: !widget.responding,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: colors.input,
                hintText: l10n.chatPermissionFreeTextHint,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: colors.border),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: widget.responding || _freeText.text.trim().isEmpty
                    ? null
                    : () => _submit(
                          item.options.isEmpty
                              ? InteractionAnswer.forElicitation(
                                  'accept',
                                  content: {'freeText': _freeText.text.trim()},
                                )
                              : InteractionAnswer.forOption(
                                  item,
                                  item.options.first,
                                  freeText: _freeText.text,
                                ),
                        ),
                child: Text(l10n.chatPermissionSubmit),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: TextStyle(fontSize: 12, color: colors.destructive),
            ),
          ],
        ],
      ),
    );
  }

  Color _optionColor(InteractionOption option, ZaiColors colors) {
    if (option.decisionKind.startsWith('reject')) {
      return colors.destructive.withValues(alpha: 0.12);
    }
    return colors.primary;
  }
}
