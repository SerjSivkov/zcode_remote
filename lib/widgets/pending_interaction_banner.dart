import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../relay/conversation_commands.dart';
import '../theme/zai_colors.dart';

/// Full-screen blocking interaction dialog (web `IQn` / `zKn`).
///
/// `userInput` / `elicitation` requests use a modal dialog (`fixed inset-0
/// z-[100]` in web), while permission requests show numbered options with
/// descriptive labels. Inline banner fallback is provided for compact layouts.
class PendingInteractionDialog extends StatelessWidget {
  const PendingInteractionDialog({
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

  static Future<void> show(
    BuildContext context, {
    required PendingInteraction interaction,
    required bool responding,
    required Future<bool> Function(InteractionAnswer answer) onRespond,
    Future<bool> Function()? onSnooze,
    bool barrierDismissible = false,
  }) =>
      showDialog<void>(
        context: context,
        barrierDismissible: barrierDismissible,
        builder: (_) => PendingInteractionDialog(
          interaction: interaction,
          responding: responding,
          onRespond: onRespond,
          onSnooze: onSnooze,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return PopScope<Object?>(
      canPop: false,
      child: Dialog(
        backgroundColor: colors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: _InteractionContent(
            interaction: interaction,
            responding: responding,
            onRespond: onRespond,
            onSnooze: onSnooze,
            numberedOptions: true,
            headerLabel: interaction.kind == 'permission'
                ? l10n.chatPermissionRequired
                : l10n.chatInputRequired,
          ),
        ),
      ),
    );
  }
}

/// Sticky inline banner + response card for a blocking desktop agent
/// interaction (web `pendingInteractions` / `resolveInteraction`).
class PendingInteractionBanner extends StatefulWidget {
  const PendingInteractionBanner({
    super.key,
    required this.interaction,
    required this.responding,
    required this.onRespond,
    this.onSnooze,
    this.numberedOptions = false,
  });

  final PendingInteraction interaction;
  final bool responding;
  final Future<bool> Function(InteractionAnswer answer) onRespond;
  final Future<bool> Function()? onSnooze;
  final bool numberedOptions;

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
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.12),
        border: Border(
          top: BorderSide(color: colors.warning.withValues(alpha: 0.4)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: _InteractionContent(
        interaction: item,
        responding: widget.responding,
        onRespond: widget.onRespond,
        onSnooze: widget.onSnooze,
        numberedOptions: widget.numberedOptions,
        headerLabel: item.kind == 'permission'
            ? l10n.chatPermissionRequired
            : l10n.chatInputRequired,
        error: _error,
        onSubmit: _submit,
        freeTextController: _freeText,
      ),
    );
  }
}

class _InteractionContent extends StatelessWidget {
  const _InteractionContent({
    required this.interaction,
    required this.responding,
    required this.onRespond,
    required this.numberedOptions,
    required this.headerLabel,
    this.onSnooze,
    this.error,
    this.onSubmit,
    this.freeTextController,
  });

  final PendingInteraction interaction;
  final bool responding;
  final Future<bool> Function(InteractionAnswer answer) onRespond;
  final bool numberedOptions;
  final String headerLabel;
  final Future<bool> Function()? onSnooze;
  final String? error;
  final Future<void> Function(InteractionAnswer)? onSubmit;
  final TextEditingController? freeTextController;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final item = interaction;
    final controller = freeTextController ?? TextEditingController();
    Future<void> submit(InteractionAnswer answer) async {
      if (onSubmit != null) return onSubmit!(answer);
      if (responding) return;
      await onRespond(answer);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(Icons.gpp_maybe_rounded, size: 16, color: colors.warning),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                headerLabel,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.foreground,
                ),
              ),
            ),
            if (onSnooze != null)
              TextButton(
                onPressed: responding ? null : onSnooze,
                child: Text(
                  l10n.chatPermissionSnooze,
                  style:
                      TextStyle(fontSize: 12, color: colors.foregroundSubtle),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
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
          const SizedBox(height: 10),
          ...item.options.asMap().entries.map((entry) {
            final index = entry.key;
            final option = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: _optionColor(option, colors),
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: responding
                      ? null
                      : () => submit(
                          InteractionAnswer.forOption(
                            item,
                            option,
                            freeText: controller.text,
                          ),
                        ),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        if (numberedOptions) ...[
                          Text(
                            '${index + 1}.',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.foregroundSubtle,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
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
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
        if (item.freeText || item.kind == 'userInput') ...[
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            obscureText: item.sensitive,
            enabled: !responding,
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
              onPressed: responding || controller.text.trim().isEmpty
                  ? null
                  : () => submit(
                        item.options.isEmpty
                            ? InteractionAnswer.forElicitation(
                                'accept',
                                content: {'freeText': controller.text.trim()},
                              )
                            : InteractionAnswer.forOption(
                                item,
                                item.options.first,
                                freeText: controller.text,
                              ),
                      ),
              child: Text(l10n.chatPermissionSubmit),
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: TextStyle(fontSize: 12, color: colors.destructive)),
        ],
      ],
    );
  }

  Color _optionColor(InteractionOption option, ZaiColors colors) {
    if (option.decisionKind.startsWith('reject')) {
      return colors.destructive.withValues(alpha: 0.12);
    }
    return colors.primary;
  }
}
