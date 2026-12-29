import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/zai_colors.dart';
import '../theme/web_ui_preferences.dart';
import 'lucide_icon.dart';

/// Action row under an assistant reply (copy, like, dislike, fork, timestamp).
class ChatMessageActionBar extends StatefulWidget {
  const ChatMessageActionBar({
    super.key,
    required this.timestamp,
    required this.copyText,
    this.feedback,
    this.showFeedbackActions = true,
    this.showReactions = true,
    this.onFeedback,
    this.onFork,
    this.forking = false,
    this.bookmarked = false,
    this.onToggleBookmark,
    this.onShare,
  });

  final String timestamp;
  final String copyText;
  final String? feedback;
  final bool showFeedbackActions;
  final bool showReactions;
  final Future<void> Function(String? nextFeedback)? onFeedback;
  final Future<void> Function()? onFork;
  final bool forking;
  final bool bookmarked;
  final VoidCallback? onToggleBookmark;
  final VoidCallback? onShare;

  @override
  State<ChatMessageActionBar> createState() => _ChatMessageActionBarState();
}

class _ChatMessageActionBarState extends State<ChatMessageActionBar> {
  bool _copied = false;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final text = widget.copyText.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _toggleFeedback(String value) async {
    final handler = widget.onFeedback;
    if (handler == null) return;
    final next = widget.feedback == value ? null : value;
    await handler(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final canCopy = widget.copyText.trim().isNotEmpty;
    final liked = widget.feedback == 'like';
    final disliked = widget.feedback == 'dislike';

    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        if (canCopy)
          _GhostIconButton(
            tooltip: l10n.copyMessageTooltip,
            onPressed: _copy,
            child: LucideIcon(
              _copied ? LucideIconKind.check : LucideIconKind.copy,
              size: 14,
              color: _copied ? colors.success : colors.foreground,
            ),
          ),
        if (widget.onShare != null)
          _GhostIconButton(
            tooltip: AppLocalizations.of(context).chatShareMessage,
            onPressed: widget.onShare,
            child: Icon(Icons.share_outlined,
                size: 15, color: colors.foreground),
          ),
        if (widget.onToggleBookmark != null)
          _GhostIconButton(
            tooltip: widget.bookmarked
                ? l10n.bookmarkedMessage
                : l10n.bookmarkMessage,
            selected: widget.bookmarked,
            selectedBackground: colors.primary.withValues(alpha: 0.12),
            selectedColor: colors.primary,
            onPressed: widget.onToggleBookmark,
            child: Icon(
              widget.bookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              size: 15,
              color: widget.bookmarked ? colors.primary : colors.foreground,
            ),
          ),
        if (widget.showFeedbackActions && widget.showReactions) ...[
          _GhostIconButton(
            tooltip: liked ? l10n.likedMessageTooltip : l10n.likeMessageTooltip,
            selected: liked,
            selectedBackground: colors.success.withValues(alpha: 0.12),
            selectedColor: colors.success,
            onPressed: widget.onFeedback == null
                ? null
                : () => unawaited(_toggleFeedback('like')),
            child: LucideIcon(
              LucideIconKind.thumbsUp,
              size: 14,
              color: liked ? colors.success : colors.foreground,
            ),
          ),
          _GhostIconButton(
            tooltip:
                disliked ? l10n.dislikedMessageTooltip : l10n.dislikeMessageTooltip,
            selected: disliked,
            selectedBackground: colors.warning.withValues(alpha: 0.12),
            selectedColor: colors.warning,
            onPressed: widget.onFeedback == null
                ? null
                : () => unawaited(_toggleFeedback('dislike')),
            child: LucideIcon(
              LucideIconKind.thumbsDown,
              size: 14,
              color: disliked ? colors.warning : colors.foreground,
            ),
          ),
          _GhostIconButton(
            tooltip: widget.forking
                ? l10n.forkMessageForking
                : l10n.forkMessageTooltip,
            onPressed: widget.onFork == null || widget.forking
                ? null
                : () => unawaited(widget.onFork!()),
            child: widget.forking
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: colors.foregroundSubtle,
                    ),
                  )
                : LucideIcon(
                    LucideIconKind.trendingUpDown,
                    size: 14,
                    color: colors.foreground,
                  ),
          ),
        ],
        if (widget.timestamp.isNotEmpty) ...[
          const SizedBox(width: 4),
          Text(
            widget.timestamp,
            style: TextStyle(fontSize: 13, color: colors.foregroundSubtlest),
          ),
        ],
      ],
    );
  }
}

/// Compact ghost icon button (`size-6`, icon `size-3.5`) matching the web UI.
class _GhostIconButton extends StatelessWidget {
  const _GhostIconButton({
    required this.tooltip,
    required this.child,
    this.onPressed,
    this.selected = false,
    this.selectedBackground,
    this.selectedColor,
  });

  final String tooltip;
  final Widget child;
  final VoidCallback? onPressed;
  final bool selected;
  final Color? selectedBackground;
  final Color? selectedColor;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: selected
            ? (selectedBackground ?? colors.hover)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(6),
          hoverColor: colors.hover,
          child: SizedBox(
            width: 24,
            height: 24,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// Copy + timestamp footer for user messages.
class ChatUserMessageFooter extends StatelessWidget {
  const ChatUserMessageFooter({
    super.key,
    required this.timestamp,
    this.onCopy,
    this.onEdit,
    this.onShare,
  });

  final String timestamp;
  final VoidCallback? onCopy;
  final VoidCallback? onEdit;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (onShare != null)
          _GhostIconButton(
            tooltip: l10n.chatShareMessage,
            onPressed: onShare,
            child: Icon(Icons.share_outlined,
                size: 15, color: colors.foreground),
          ),
        if (onEdit != null)
          _GhostIconButton(
            tooltip: l10n.chatEditLastRequest,
            onPressed: onEdit,
            child: Icon(Icons.edit_outlined, size: 15, color: colors.foreground),
          ),
        if (onCopy != null)
          _GhostIconButton(
            tooltip: l10n.copyMessageTooltip,
            onPressed: onCopy,
            child: LucideIcon(
              LucideIconKind.copy,
              size: 14,
              color: colors.foreground,
            ),
          ),
        if (timestamp.isNotEmpty)
          Text(
            timestamp,
            style: TextStyle(fontSize: 13, color: colors.foregroundSubtlest),
          ),
      ],
    );
  }
}
