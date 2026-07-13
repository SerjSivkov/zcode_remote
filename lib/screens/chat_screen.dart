import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../l10n/app_localizations.dart';
import '../relay/chat_cubit.dart';
import '../relay/models/chat_message.dart';
import '../relay/models/remote_task.dart';
import '../relay/models/tool_diff.dart';
import '../relay/relay_client.dart';
import '../utils/markdown.dart';

/// Native chat view for a single task: renders the message history (text,
/// reasoning, tool calls) streamed over the RPC bridge, and refreshes live.
class ChatScreen extends StatelessWidget {
  const ChatScreen({
    super.key,
    required this.relay,
    required this.task,
    this.workspaceIdentity,
  });

  final RelayClient relay;
  final RemoteTask task;
  final String? workspaceIdentity;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChatCubit(
        relay: relay,
        task: task,
        workspaceIdentity: workspaceIdentity,
      )..start(),
      child: _ChatView(task: task),
    );
  }
}

class _ChatView extends StatelessWidget {
  const _ChatView({required this.task});

  final RemoteTask task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final title = task.title.isEmpty ? l10n.untitledTask : task.title;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontSize: 16),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            Text(
              task.workspaceLabel.isEmpty
                  ? task.workspacePath
                  : task.workspaceLabel,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.refreshTooltip,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => context.read<ChatCubit>().refresh(),
          ),
        ],
      ),
      body: BlocBuilder<ChatCubit, ChatState>(
        builder: (context, state) => _Body(state: state),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (state.status) {
      case ChatStatus.connecting:
      case ChatStatus.waitingBridge:
        return _Centered(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(l10n.connectingToSession),
            ],
          ),
        );
      case ChatStatus.error:
        return _Centered(
          child: Text(
            state.error ?? l10n.chatLoadError,
            textAlign: TextAlign.center,
          ),
        );
      case ChatStatus.live:
        if (state.messages.isEmpty) {
          return _Centered(child: Text(l10n.noMessagesYet));
        }
        return _MessageList(
          messages: state.messages,
          isRunning: state.isTaskRunning,
        );
    }
  }
}

class _MessageList extends StatefulWidget {
  const _MessageList({required this.messages, required this.isRunning});

  final List<ChatMessage> messages;
  final bool isRunning;

  @override
  State<_MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<_MessageList> {
  final _controller = ScrollController();

  /// Whether the view is pinned to the bottom. While true, new content keeps
  /// the latest message in view; once the user scrolls up to read history we
  /// stop auto-scrolling and offer a jump-to-bottom button instead.
  bool _stuckToBottom = true;

  /// Distance from the bottom (px) still considered "at the bottom".
  static const _bottomThreshold = 120.0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    // First layout: jump to the newest message.
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom());
  }

  @override
  void didUpdateWidget(_MessageList old) {
    super.didUpdateWidget(old);
    // New/updated content arrived: follow it only if the user was at bottom.
    if (_stuckToBottom) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom());
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final atBottom = _controller.position.pixels >=
        _controller.position.maxScrollExtent - _bottomThreshold;
    if (atBottom != _stuckToBottom) {
      setState(() => _stuckToBottom = atBottom);
    }
  }

  void _jumpToBottom({bool animated = false}) {
    if (!_controller.hasClients) return;
    final target = _controller.position.maxScrollExtent;
    if (animated) {
      _controller.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } else {
      _controller.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final messages = widget.messages;
    final isRunning = widget.isRunning;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () async => context.read<ChatCubit>().refresh(),
          child: ListView.builder(
            controller: _controller,
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: messages.length + (isRunning ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= messages.length) return const _RunningIndicator();
              return _MessageBubble(message: messages[index]);
            },
          ),
        ),
        if (!_stuckToBottom)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.small(
              heroTag: 'chat-jump-bottom',
              tooltip: l10n.jumpToLastMessageTooltip,
              onPressed: () {
                setState(() => _stuckToBottom = true);
                _jumpToBottom(animated: true);
              },
              child: const Icon(Icons.arrow_downward_rounded),
            ),
          ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final changed = message.changedFiles;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          _RoleLabel(role: message.role, model: message.model),
          const SizedBox(height: 4),
          for (final part in message.parts)
            _PartView(part: part, isUser: isUser),
          if (changed.isNotEmpty) ...[
            const SizedBox(height: 4),
            _ChangedFilesSummary(files: changed),
          ],
        ],
      ),
    );
  }
}

class _RoleLabel extends StatelessWidget {
  const _RoleLabel({required this.role, this.model});

  final ChatRole role;
  final String? model;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final label = switch (role) {
      ChatRole.user => l10n.roleYou,
      ChatRole.assistant => model?.isNotEmpty == true ? model! : l10n.roleAgent,
      ChatRole.system => l10n.roleSystem,
      ChatRole.unknown => '',
    };
    if (label.isEmpty) return const SizedBox.shrink();
    return Text(
      label,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.outline,
      ),
    );
  }
}

class _PartView extends StatelessWidget {
  const _PartView({required this.part, required this.isUser});

  final ChatPart part;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    return switch (part) {
      TextPart(:final text) => _TextBubble(text: text, isUser: isUser),
      ReasoningPart(:final text) => _ReasoningBubble(text: text),
      ToolPart() => _ToolBubble(tool: part as ToolPart),
    };
  }
}

class _TextBubble extends StatelessWidget {
  const _TextBubble({required this.text, required this.isUser});

  final String text;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = isUser
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surfaceContainerHighest;
    final fg = isUser
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurface;

    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.85,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      // User text is plain; the agent emits Markdown, so render it formatted.
      child: isUser
          ? SelectableText(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(color: fg),
            )
          : MarkdownText(
              text,
              baseStyle: theme.textTheme.bodyMedium,
              color: fg,
            ),
    );
  }
}

/// Collapsible reasoning ("thinking") block.
class _ReasoningBubble extends StatefulWidget {
  const _ReasoningBubble({required this.text});

  final String text;

  @override
  State<_ReasoningBubble> createState() => _ReasoningBubbleState();
}

class _ReasoningBubbleState extends State<_ReasoningBubble> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final preview = widget.text.replaceAll('\n', ' ');
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                Icon(Icons.psychology_outlined,
                    size: 16, color: theme.colorScheme.outline),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _expanded ? l10n.reasoningTitle : preview,
                    maxLines: _expanded ? null : 1,
                    overflow: _expanded ? null : TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                Icon(
                  _expanded ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: theme.colorScheme.outline,
                ),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 6),
            SelectableText(
              widget.text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A tool call with expandable input/output.
class _ToolBubble extends StatefulWidget {
  const _ToolBubble({required this.tool});

  final ToolPart tool;

  @override
  State<_ToolBubble> createState() => _ToolBubbleState();
}

class _ToolBubbleState extends State<_ToolBubble> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final tool = widget.tool;
    final diff = tool.diff;
    final hasDiff = diff != null && !diff.isEmpty;
    final hasOutput = tool.output != null && tool.output!.isNotEmpty;
    final hasBody = hasDiff || hasOutput;

    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: hasBody ? () => setState(() => _expanded = !_expanded) : null,
            child: Row(
              children: [
                _ToolStatusIcon(status: tool.status),
                const SizedBox(width: 8),
                Text(
                  tool.toolName,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
                if (tool.inputSummary != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      diff?.filePath ?? tool.inputSummary!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                  ),
                ] else if (hasDiff && diff.filePath != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      diff.filePath!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                  ),
                ] else
                  const Spacer(),
                if (hasDiff) _DiffStat(added: diff.added, removed: diff.removed),
                if (hasBody)
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: theme.colorScheme.outline,
                  ),
              ],
            ),
          ),
          if (_expanded && hasDiff) ...[
            const SizedBox(height: 8),
            _DiffView(diff: diff),
          ],
          if (_expanded && !hasDiff && hasOutput) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(6),
              ),
              child: SelectableText(
                _truncate(l10n, tool.output!),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _truncate(AppLocalizations l10n, String s) =>
      s.length > 4000 ? '${s.substring(0, 4000)}\n${l10n.outputTruncated}' : s;
}

/// Compact `+N −M` add/remove counter shown in the tool header.
class _DiffStat extends StatelessWidget {
  const _DiffStat({required this.added, required this.removed});

  final int added;
  final int removed;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context)
        .textTheme
        .labelSmall
        ?.copyWith(fontFamily: 'monospace', fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (added > 0)
            Text('+$added', style: style?.copyWith(color: _diffAddFg(context))),
          if (added > 0 && removed > 0) const SizedBox(width: 4),
          if (removed > 0)
            Text('−$removed',
                style: style?.copyWith(color: _diffRemoveFg(context))),
        ],
      ),
    );
  }
}

/// Renders a [ToolDiff] as highlighted lines: additions on a green wash,
/// removals on a red wash, hunk headers dimmed, context plain.
class _DiffView extends StatelessWidget {
  const _DiffView({required this.diff});

  final ToolDiff diff;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mono = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      height: 1.35,
    );

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      // Long lines wrap rather than scroll horizontally: a horizontal
      // scroll view gives unbounded width, under which the per-line
      // Expanded can't lay out and the diff renders blank.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in diff.lines) _DiffLineRow(line: line, style: mono),
        ],
      ),
    );
  }
}

class _DiffLineRow extends StatelessWidget {
  const _DiffLineRow({required this.line, required this.style});

  final DiffLine line;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, gutter) = switch (line.kind) {
      DiffLineKind.added => (_diffAddBg(context), _diffAddFg(context), '+'),
      DiffLineKind.removed =>
        (_diffRemoveBg(context), _diffRemoveFg(context), '−'),
      DiffLineKind.hunk => (
          Theme.of(context).colorScheme.surfaceContainerHighest,
          Theme.of(context).colorScheme.outline,
          '',
        ),
      DiffLineKind.context => (
          Colors.transparent,
          Theme.of(context).colorScheme.onSurfaceVariant,
          ' ',
        ),
    };

    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 12,
            child: Text(gutter, style: style?.copyWith(color: fg)),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              line.text.isEmpty ? ' ' : line.text,
              style: style?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Collapsible "N files changed +X −Y" summary listing each touched file with
/// its add/remove counts; tapping a file expands its highlighted diff.
class _ChangedFilesSummary extends StatefulWidget {
  const _ChangedFilesSummary({required this.files});

  final List<ChangedFile> files;

  @override
  State<_ChangedFilesSummary> createState() => _ChangedFilesSummaryState();
}

class _ChangedFilesSummaryState extends State<_ChangedFilesSummary> {
  bool _open = true;
  final _expandedFiles = <String>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final files = widget.files;
    final totalAdded = files.fold(0, (s, f) => s + f.added);
    final totalRemoved = files.fold(0, (s, f) => s + f.removed);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    _open
                        ? Icons.expand_more_rounded
                        : Icons.chevron_right_rounded,
                    size: 18,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    l10n.changedFilesCount(files.length),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(width: 8),
                  if (totalAdded > 0)
                    Text('+$totalAdded',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600,
                          color: _diffAddFg(context),
                        )),
                  if (totalAdded > 0 && totalRemoved > 0)
                    const SizedBox(width: 6),
                  if (totalRemoved > 0)
                    Text('−$totalRemoved',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600,
                          color: _diffRemoveFg(context),
                        )),
                ],
              ),
            ),
          ),
          if (_open)
            for (final file in files)
              _ChangedFileRow(
                file: file,
                expanded: _expandedFiles.contains(file.path),
                onToggle: () => setState(() {
                  if (!_expandedFiles.remove(file.path)) {
                    _expandedFiles.add(file.path);
                  }
                }),
              ),
        ],
      ),
    );
  }
}

class _ChangedFileRow extends StatelessWidget {
  const _ChangedFileRow({
    required this.file,
    required this.expanded,
    required this.onToggle,
  });

  final ChangedFile file;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 1, color: theme.colorScheme.outlineVariant),
        InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.insert_drive_file_outlined,
                    size: 16, color: theme.colorScheme.outline),
                const SizedBox(width: 8),
                Flexible(
                  child: RichText(
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: theme.textTheme.bodyMedium,
                      children: [
                        TextSpan(text: file.fileName),
                        if (file.directory.isNotEmpty)
                          TextSpan(
                            text: '  ${file.directory}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (file.added > 0)
                  Text('+${file.added}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: _diffAddFg(context),
                      )),
                if (file.added > 0 && file.removed > 0)
                  const SizedBox(width: 4),
                if (file.removed > 0)
                  Text('−${file.removed}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: _diffRemoveFg(context),
                      )),
                const SizedBox(width: 4),
                Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: theme.colorScheme.outline,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Column(
              children: [
                for (final diff in file.diffs)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _DiffView(diff: diff),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

// Diff palette: theme-aware washes that read on both light and dark surfaces.
Color _diffAddBg(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0x3327D17F)
    : const Color(0x2216A34A);
Color _diffAddFg(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFF7EE2B0)
    : const Color(0xFF15803D);
Color _diffRemoveBg(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0x33F0616D)
    : const Color(0x22DC2626);
Color _diffRemoveFg(BuildContext c) => Theme.of(c).brightness == Brightness.dark
    ? const Color(0xFFF19AA1)
    : const Color(0xFFB91C1C);

class _ToolStatusIcon extends StatelessWidget {
  const _ToolStatusIcon({required this.status});

  final ToolStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      ToolStatus.running ||
      ToolStatus.pending =>
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ToolStatus.completed => Icon(Icons.check_circle_outline_rounded,
          size: 16, color: scheme.primary),
      ToolStatus.error =>
        Icon(Icons.error_outline_rounded, size: 16, color: scheme.error),
      ToolStatus.unknown =>
        Icon(Icons.build_outlined, size: 16, color: scheme.outline),
    };
  }
}

class _RunningIndicator extends StatelessWidget {
  const _RunningIndicator();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(l10n.agentWorking,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline)),
        ],
      ),
    );
  }
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Center(child: Padding(padding: const EdgeInsets.all(32), child: child));
}
