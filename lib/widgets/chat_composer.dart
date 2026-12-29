
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../utils/voice_input.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../relay/model_provider_catalog.dart';
import '../theme/zai_colors.dart';

class ChatComposer extends StatelessWidget {
  const ChatComposer({
    super.key,
    this.header,
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.canSend,
    required this.placeholder,
    required this.mode,
    required this.thoughtLevel,
    required this.model,
    required this.providers,
    required this.modelsLoading,
    required this.modelsError,
    required this.onChanged,
    required this.onSend,
    this.onStop,
    this.onVoiceResult,
    this.deliveryMode = 'sendNow',
    this.onToggleDeliveryMode,
    this.onPickAttachment,
    this.attachments = const [],
    this.attachmentProgress,
    this.usageSummary,
    this.onRemoveAttachment,
    this.isTaskRunning = false,
    required this.onInsertToken,
    required this.onModeChanged,
    required this.onThoughtLevelChanged,
    required this.onModelChanged,
    required this.onOpenModelPicker,
  });

  final Widget? header;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final bool canSend;
  final String placeholder;
  final AgentMode mode;
  final ThoughtLevel thoughtLevel;
  final ModelSelection? model;
  final List<ModelProviderInfo> providers;
  final bool modelsLoading;
  final String? modelsError;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback? onStop;
  final ValueChanged<String>? onVoiceResult;
  final String deliveryMode;
  final VoidCallback? onToggleDeliveryMode;
  final Future<void> Function(String path, String name, String mime)?
      onPickAttachment;
  final List<String> attachments;
  final Map<String, double>? attachmentProgress;
  final String? usageSummary;
  final ValueChanged<int>? onRemoveAttachment;
  final bool isTaskRunning;
  final ValueChanged<String> onInsertToken;
  final ValueChanged<AgentMode> onModeChanged;
  final ValueChanged<ThoughtLevel> onThoughtLevelChanged;
  final ValueChanged<ModelSelection> onModelChanged;
  final Future<void> Function() onOpenModelPicker;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?header,
              if (usageSummary != null && usageSummary!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: Text(
                    usageSummary!,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.foregroundSubtlest,
                    ),
                  ),
                ),
              if (attachments.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < attachments.length; i++)
                        InputChip(
                          avatar: attachmentProgress != null &&
                                  attachmentProgress![attachments[i]] != null
                              ? SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    value: attachmentProgress![attachments[i]],
                                  ),
                                )
                              : const Icon(Icons.attach_file_rounded, size: 14),
                          label: Text(
                            attachments[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12),
                          ),
                          onDeleted: onRemoveAttachment == null
                              ? null
                              : () => onRemoveAttachment!(i),
                        ),
                    ],
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.input,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        enabled: !sending,
                        minLines: 2,
                        maxLines: 6,
                        textInputAction: TextInputAction.newline,
                        onChanged: onChanged,
                        onSubmitted: (_) {
                          if (canSend) onSend();
                        },
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.4,
                          color: colors.foreground,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: placeholder,
                          hintStyle: TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            color: colors.foregroundSubtlest,
                          ),
                        ),
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(20000),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                      child: _ComposerToolbar(
                        sending: sending,
                        canSend: canSend,
                        isTaskRunning: isTaskRunning,
                        onStop: onStop,
                        onVoiceResult: onVoiceResult,
                        deliveryMode: deliveryMode,
                        onToggleDeliveryMode: onToggleDeliveryMode,
                        onPickAttachment: onPickAttachment,
                        mode: mode,
                        thoughtLevel: thoughtLevel,
                        model: model,
                        providers: providers,
                        modelsLoading: modelsLoading,
                        modelsError: modelsError,
                        onSend: onSend,
                        onInsertToken: onInsertToken,
                        onModeChanged: onModeChanged,
                        onThoughtLevelChanged: onThoughtLevelChanged,
                        onModelChanged: onModelChanged,
                        onOpenModelPicker: onOpenModelPicker,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComposerToolbar extends StatelessWidget {
  const _ComposerToolbar({
    required this.sending,
    required this.canSend,
    required this.isTaskRunning,
    this.onStop,
    this.onVoiceResult,
    this.deliveryMode = 'sendNow',
    this.onToggleDeliveryMode,
    this.onPickAttachment,
    required this.mode,
    required this.thoughtLevel,
    required this.model,
    required this.providers,
    required this.modelsLoading,
    required this.modelsError,
    required this.onSend,
    required this.onInsertToken,
    required this.onModeChanged,
    required this.onThoughtLevelChanged,
    required this.onModelChanged,
    required this.onOpenModelPicker,
  });

  final bool sending;
  final bool canSend;
  final bool isTaskRunning;
  final VoidCallback? onStop;
  final ValueChanged<String>? onVoiceResult;
  final String deliveryMode;
  final VoidCallback? onToggleDeliveryMode;
  final Future<void> Function(String path, String name, String mime)?
      onPickAttachment;
  final AgentMode mode;
  final ThoughtLevel thoughtLevel;
  final ModelSelection? model;
  final List<ModelProviderInfo> providers;
  final bool modelsLoading;
  final String? modelsError;
  final VoidCallback onSend;
  final ValueChanged<String> onInsertToken;
  final ValueChanged<AgentMode> onModeChanged;
  final ValueChanged<ThoughtLevel> onThoughtLevelChanged;
  final ValueChanged<ModelSelection> onModelChanged;
  final Future<void> Function() onOpenModelPicker;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Row(
            children: [
              _AddContextButton(
                enabled: !sending,
                onInsertToken: onInsertToken,
                onPickAttachment: onPickAttachment,
              ),
              if (onVoiceResult != null)
                _VoiceInputButton(
                  enabled: !sending,
                  onResult: onVoiceResult!,
                ),
              Flexible(
                child: _ModeButton(
                  mode: mode,
                  enabled: !sending,
                  onChanged: onModeChanged,
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: _ModelButton(
                  model: model,
                  providers: providers,
                  loading: modelsLoading,
                  error: modelsError,
                  enabled: !sending,
                  onChanged: onModelChanged,
                  onOpen: onOpenModelPicker,
                ),
              ),
              _ThoughtLevelButton(
                level: thoughtLevel,
                enabled: !sending,
                onChanged: onThoughtLevelChanged,
              ),
              const SizedBox(width: 4),
              if (onToggleDeliveryMode != null)
                TextButton(
                  onPressed: sending ? null : onToggleDeliveryMode,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 28),
                  ),
                  child: Text(
                    deliveryMode == 'enqueue'
                        ? l10n.chatQueueEnqueue
                        : l10n.chatQueueSendNow,
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              _SendButton(
                canSend: canSend,
                sending: sending,
                isTaskRunning: isTaskRunning,
                onSend: onSend,
                onStop: onStop,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AddContextButton extends StatelessWidget {
  const _AddContextButton({
    required this.enabled,
    required this.onInsertToken,
    this.onPickAttachment,
  });

  final bool enabled;
  final ValueChanged<String> onInsertToken;
  final Future<void> Function(String path, String name, String mime)?
      onPickAttachment;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_ContextAction>(
      tooltip: l10n.addContextTooltip,
      enabled: enabled,
      offset: const Offset(0, -8),
      position: PopupMenuPosition.over,
      color: colors.menu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      constraints: const BoxConstraints(minWidth: 208, maxWidth: 220),
      onSelected: (action) {
        switch (action) {
          case _ContextAction.mention:
            onInsertToken('@');
          case _ContextAction.session:
            onInsertToken('#');
          case _ContextAction.command:
            onInsertToken('/');
          case _ContextAction.attachment:
            if (onPickAttachment != null) _pickFile(context, onPickAttachment!);
        }
      },
      itemBuilder: (context) => [
        _contextItem(
          context,
          value: _ContextAction.mention,
          icon: Icons.alternate_email_rounded,
          label: l10n.insertAtMention,
        ),
        _contextItem(
          context,
          value: _ContextAction.session,
          icon: Icons.forum_outlined,
          label: l10n.insertHashSession,
        ),
        _contextItem(
          context,
          value: _ContextAction.command,
          icon: Icons.terminal_rounded,
          label: l10n.insertSlashCommand,
        ),
        if (onPickAttachment != null)
          _contextItem(
            context,
            value: _ContextAction.attachment,
            icon: Icons.attach_file_rounded,
            label: l10n.chatAddAttachment,
          ),
      ],
      child: SizedBox(
        width: 28,
        height: 28,
        child: Icon(
          Icons.add_rounded,
          size: 18,
          color: enabled ? colors.foreground : colors.foregroundSubtlest,
        ),
      ),
    );
  }

  PopupMenuItem<_ContextAction> _contextItem(
    BuildContext context, {
    required _ContextAction value,
    required IconData icon,
    required String label,
  }) {
    final colors = ZaiColors.of(context);
    return PopupMenuItem(
      value: value,
      height: 36,
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: colors.foreground),
            ),
          ),
        ],
      ),
    );
  }
}

enum _ContextAction { mention, session, command, attachment }

Future<void> _pickFile(
  BuildContext context,
  Future<void> Function(String path, String name, String mime) onPick,
) async {
  final result = await FilePicker.pickFiles(withData: false);
  final file = result?.files.firstOrNull;
  if (file == null) return;
  final path = file.path;
  if (path == null) return;
  final mime = _mimeFromExtension(file.extension);
  await onPick(path, file.name, mime);
}


class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.mode,
    required this.enabled,
    required this.onChanged,
  });

  final AgentMode mode;
  final bool enabled;
  final ValueChanged<AgentMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final isYolo = mode == AgentMode.yolo;
    final accent = isYolo ? colors.warning : colors.foreground;

    return PopupMenuButton<AgentMode>(
      tooltip: l10n.switchModeTooltip,
      enabled: enabled,
      offset: const Offset(0, -8),
      position: PopupMenuPosition.over,
      color: colors.menu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      // Web select content is `w-64`.
      constraints: const BoxConstraints(minWidth: 256, maxWidth: 256),
      padding: EdgeInsets.zero,
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final option in AgentMode.values)
          _modeItem(context, option, selected: option == mode),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_modeIcon(mode), size: 16, color: accent),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                _modeLabel(l10n, mode),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: accent,
                  height: 1.25,
                ),
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: colors.foregroundSubtle,
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<AgentMode> _modeItem(
    BuildContext context,
    AgentMode option, {
    required bool selected,
  }) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return PopupMenuItem(
      value: option,
      height: 56,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    _modeIcon(option),
                    size: 18,
                    color: colors.foreground,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _modeLabel(l10n, option),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _modeDescription(l10n, option),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: colors.foregroundSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (selected)
            Positioned(
              right: 0,
              top: 2,
              child: Icon(
                Icons.check_rounded,
                size: 16,
                color: colors.foregroundSubtle,
              ),
            ),
        ],
      ),
    );
  }

  /// Matches web lucide icons: hand / shield-check / notepad-text / shield-alert.
  IconData _modeIcon(AgentMode mode) => switch (mode) {
        AgentMode.build => Icons.front_hand_outlined,
        AgentMode.edit => Icons.verified_user_outlined,
        AgentMode.plan => Icons.note_alt_outlined,
        AgentMode.yolo => Icons.gpp_maybe_outlined,
      };

  String _modeLabel(AppLocalizations l10n, AgentMode mode) => switch (mode) {
        AgentMode.build => l10n.modeAskBeforeChanges,
        AgentMode.edit => l10n.modeEditAutomatically,
        AgentMode.plan => l10n.modePlan,
        AgentMode.yolo => l10n.modeFullAccess,
      };

  String _modeDescription(AppLocalizations l10n, AgentMode mode) =>
      switch (mode) {
        AgentMode.build => l10n.modeAskBeforeChangesDesc,
        AgentMode.edit => l10n.modeEditAutomaticallyDesc,
        AgentMode.plan => l10n.modePlanDesc,
        AgentMode.yolo => l10n.modeFullAccessDesc,
      };
}

class _ModelButton extends StatelessWidget {
  const _ModelButton({
    required this.model,
    required this.providers,
    required this.loading,
    required this.error,
    required this.enabled,
    required this.onChanged,
    required this.onOpen,
  });

  final ModelSelection? model;
  final List<ModelProviderInfo> providers;
  final bool loading;
  final String? error;
  final bool enabled;
  final ValueChanged<ModelSelection> onChanged;
  final Future<void> Function() onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final label = model == null
        ? (loading ? '…' : l10n.chooseModelTooltip)
        : truncateMiddle(model!.label, maxChars: 11);

    return MenuAnchor(
      alignmentOffset: const Offset(0, -4),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.menu),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.border),
          ),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
        maximumSize: WidgetStatePropertyAll(
          Size(MediaQuery.sizeOf(context).width - 32, 420),
        ),
      ),
      builder: (context, controller, _) {
        return Tooltip(
          message: model?.label ?? l10n.chooseModelTooltip,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: !enabled
                ? null
                : () async {
                    await onOpen();
                    if (!context.mounted) return;
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open(position: const Offset(0, -8));
                    }
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.foreground,
                        height: 1.25,
                      ),
                    ),
                  ),
                  if (loading)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: colors.foregroundSubtle,
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: colors.foregroundSubtle,
                    ),
                ],
              ),
            ),
          ),
        );
      },
      menuChildren: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: Text(
              error!,
              style: TextStyle(fontSize: 11, color: colors.destructive),
            ),
          ),
        if (providers.isEmpty && !loading)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Text(
              l10n.noModelsAvailable,
              style: TextStyle(
                fontSize: 13,
                color: colors.foregroundSubtle,
              ),
            ),
          ),
        for (final provider in providers)
          SubmenuButton(
            style: ButtonStyle(
              minimumSize: const WidgetStatePropertyAll(Size(192, 32)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)) {
                  return colors.menuHover;
                }
                return Colors.transparent;
              }),
            ),
            submenuIcon: const WidgetStatePropertyAll(
              Icon(Icons.chevron_right_rounded, size: 16),
            ),
            trailingIcon: model?.providerId == provider.id
                ? Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: colors.foregroundSubtle,
                  )
                : const SizedBox.shrink(),
            menuStyle: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(colors.menu),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: colors.border),
                ),
              ),
              padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
            ),
            menuChildren: [
              for (final modelId in provider.modelIds)
                MenuItemButton(
                  onPressed: () {
                    onChanged(
                      ModelSelection(
                        providerId: provider.id,
                        providerName: provider.name,
                        modelId: modelId,
                      ),
                    );
                  },
                  trailingIcon: model?.providerId == provider.id &&
                          model?.modelId == modelId
                      ? Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: colors.foregroundSubtle,
                        )
                      : null,
                  child: Text(
                    modelId,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.foreground,
                    ),
                  ),
                ),
            ],
            child: Text(
              provider.name,
              style: TextStyle(
                fontSize: 12,
                color: colors.foreground,
                height: 1.25,
              ),
            ),
          ),
      ],
    );
  }
}

class _ThoughtLevelButton extends StatelessWidget {
  const _ThoughtLevelButton({
    required this.level,
    required this.enabled,
    required this.onChanged,
  });

  final ThoughtLevel level;
  final bool enabled;
  final ValueChanged<ThoughtLevel> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return PopupMenuButton<ThoughtLevel>(
      tooltip: l10n.thoughtLevelTooltip,
      enabled: enabled,
      offset: const Offset(0, -8),
      position: PopupMenuPosition.over,
      color: colors.menu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      constraints: const BoxConstraints(minWidth: 160, maxWidth: 200),
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final option in ThoughtLevel.values)
          PopupMenuItem(
            value: option,
            height: 36,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _levelLabel(l10n, option),
                    style: TextStyle(fontSize: 13, color: colors.foreground),
                  ),
                ),
                if (option == level)
                  Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: colors.foregroundSubtle,
                  ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.psychology_outlined,
              size: 16,
              color: colors.foreground,
            ),
            const SizedBox(width: 4),
            _ThoughtBar(fraction: level.barFraction, color: colors.success),
            const SizedBox(width: 4),
            Text(
              _levelLabel(l10n, level),
              style: TextStyle(
                fontSize: 13,
                color: colors.foreground,
                height: 1.25,
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: colors.foregroundSubtle,
            ),
          ],
        ),
      ),
    );
  }

  String _levelLabel(AppLocalizations l10n, ThoughtLevel level) =>
      switch (level) {
        ThoughtLevel.low => l10n.thoughtLevelLow,
        ThoughtLevel.medium => l10n.thoughtLevelMedium,
        ThoughtLevel.high => l10n.thoughtLevelHigh,
        ThoughtLevel.xhigh => l10n.thoughtLevelExtraHigh,
      };
}

class _ThoughtBar extends StatelessWidget {
  const _ThoughtBar({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 4,
      height: 14,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: fraction.clamp(0.15, 1.0),
            widthFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.canSend,
    required this.sending,
    required this.isTaskRunning,
    required this.onSend,
    this.onStop,
  });

  final bool canSend;
  final bool sending;
  final bool isTaskRunning;
  final VoidCallback onSend;
  final VoidCallback? onStop;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final stop = isTaskRunning && onStop != null;
    return Tooltip(
      message: stop ? l10n.chatStop : l10n.sendMessage,
      child: SizedBox(
        width: 28,
        height: 28,
        child: Material(
          color: stop
              ? colors.destructive
              : canSend
                  ? colors.primary
                  : colors.primary.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: stop ? onStop : (canSend ? onSend : null),
            borderRadius: BorderRadius.circular(8),
            child: Center(
              child: sending
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.primaryForeground,
                      ),
                    )
                  : Icon(
                      stop ? Icons.stop_rounded : Icons.arrow_upward_rounded,
                      size: 16,
                      color: colors.primaryForeground,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}


/// Mobile focus policy mirroring the web client's `npn` helper: on a mobile
/// viewport the composer never focuses automatically (`skip`), so the soft
/// keyboard only opens on an explicit user tap/insert action.
enum ComposerFocusPolicy { skip, defer, focusNow }

ComposerFocusPolicy resolveComposerFocusPolicy({
  required bool autoFocusEnabled,
  required bool disabled,
  bool isMobileViewport = true,
}) {
  if (!autoFocusEnabled || isMobileViewport) return ComposerFocusPolicy.skip;
  if (disabled) return ComposerFocusPolicy.defer;
  return ComposerFocusPolicy.focusNow;
}

/// True when a narrow mobile screen should use the compact chat header
/// (web `compactForRemoteControl`).
bool isCompactChatHeader(double screenWidth) => screenWidth < 400;

String _mimeFromExtension(String? ext) => switch (ext?.toLowerCase()) {
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'pdf' => 'application/pdf',
      'txt' || 'md' => 'text/plain',
      'json' => 'application/json',
      'zip' => 'application/zip',
      _ => 'application/octet-stream',
    };

class _VoiceInputButton extends StatefulWidget {
  const _VoiceInputButton({required this.enabled, required this.onResult});

  final bool enabled;
  final ValueChanged<String> onResult;

  @override
  State<_VoiceInputButton> createState() => _VoiceInputButtonState();
}

class _VoiceInputButtonState extends State<_VoiceInputButton> {
  final _voice = VoiceInputController();
  bool _listening = false;

  @override
  void dispose() {
    _voice.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 28, height: 28),
      tooltip: _listening ? l10n.voiceListening : l10n.voiceInput,
      icon: Icon(
        _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
        size: 16,
        color: _listening ? colors.destructive : colors.foreground,
      ),
      onPressed: widget.enabled
          ? () async {
              if (_listening) {
                await _voice.stop();
                if (mounted) setState(() => _listening = false);
                return;
              }
              final started = await _voice.start((text) {
                if (text.isNotEmpty) widget.onResult(text);
              });
              if (mounted && started) setState(() => _listening = true);
            }
          : null,
    );
  }
}
