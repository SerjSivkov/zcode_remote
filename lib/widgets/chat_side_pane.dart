import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../relay/git_service.dart';
import '../relay/models/tool_diff.dart';
import '../theme/zai_colors.dart';
import 'tool_diff_view.dart';

/// Side pane tab kinds matching the web remote side panel.
enum SidePaneTabKind { review, terminal, browser }

/// Mobile side pane: tab picker, Review (git changes), Terminal, Browser.
class ChatSidePane extends StatefulWidget {
  const ChatSidePane({
    super.key,
    required this.workspacePath,
    required this.workspaceLabel,
    required this.git,
    required this.bridgeReady,
    required this.onClose,
    this.initialTab,
  });

  final String workspacePath;
  final String workspaceLabel;
  final GitService git;
  final bool bridgeReady;
  final VoidCallback onClose;
  final SidePaneTabKind? initialTab;

  @override
  State<ChatSidePane> createState() => _ChatSidePaneState();
}

class _ChatSidePaneState extends State<ChatSidePane> {
  final List<SidePaneTabKind> _tabs = [];
  SidePaneTabKind? _activeTab;

  String _gitSourceId = 'unstaged';
  List<GitChangeInfo> _changes = const [];
  bool _gitLoading = false;
  String? _gitError;
  final _expandedPaths = <String>{};
  final _diffCache = <String, _GitDiffState>{};

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTab;
    if (initial != null) {
      _tabs.add(initial);
      _activeTab = initial;
      if (initial == SidePaneTabKind.review) {
        unawaited(_loadGitChanges());
      }
    }
  }

  void _openTab(SidePaneTabKind tab) {
    setState(() {
      if (!_tabs.contains(tab)) _tabs.add(tab);
      _activeTab = tab;
    });
    if (tab == SidePaneTabKind.review) {
      unawaited(_loadGitChanges());
    }
  }

  void _closeTab(SidePaneTabKind tab) {
    setState(() {
      _tabs.remove(tab);
      if (_activeTab == tab) {
        _activeTab = _tabs.isEmpty ? null : _tabs.last;
      }
    });
    if (_tabs.isEmpty) {
      widget.onClose();
    }
  }

  Future<void> _loadGitChanges() async {
    if (!widget.bridgeReady) return;
    setState(() {
      _gitLoading = true;
      _gitError = null;
    });
    try {
      final refresh = await widget.git.refresh(
        workspacePath: widget.workspacePath,
      );
      if (!mounted) return;
      final changes = _gitSourceId == 'staged'
          ? refresh.stagedChanges
          : refresh.unstagedChanges;
      setState(() {
        _changes = changes;
        _gitLoading = false;
        _expandedPaths.clear();
        _diffCache.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _gitLoading = false;
        _gitError = e.toString();
      });
    }
  }

  Future<void> _toggleFile(GitChangeInfo change) async {
    final path = change.path;
    if (_expandedPaths.contains(path)) {
      setState(() => _expandedPaths.remove(path));
      return;
    }
    setState(() => _expandedPaths.add(path));
    final cached = _diffCache[path];
    if (cached != null && (cached.diff != null || cached.loading)) return;

    setState(() => _diffCache[path] = _GitDiffState.loading());
    try {
      final result = await widget.git.getDiff(
        workspacePath: widget.workspacePath,
        path: path,
        sourceId: _gitSourceId,
      );
      if (!mounted) return;
      setState(() {
        _diffCache[path] = _GitDiffState.ready(_toolDiffFromGit(result));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _diffCache[path] = _GitDiffState.error(e.toString());
      });
    }
  }

  ToolDiff? _toolDiffFromGit(GitFileDiffResult result) {
    final patch = result.patch?.trim();
    if (patch != null && patch.isNotEmpty) {
      final parsed = parseUnifiedDiff(patch);
      if (parsed != null) {
        return ToolDiff(lines: parsed.lines, filePath: result.path);
      }
    }
    final before = result.beforeContent ?? '';
    final after = result.afterContent ?? '';
    if (before.isNotEmpty || after.isNotEmpty) {
      return ToolDiff(
        lines: diffLines(before, after),
        filePath: result.path,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final width = MediaQuery.sizeOf(context).width * 0.88;
    final paneWidth = width.clamp(0, 448).toDouble();

    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Semantics(
              label: AppLocalizations.of(context).collapseSidePane,
              button: true,
              child: GestureDetector(
                onTap: widget.onClose,
                child: Container(color: colors.background.withValues(alpha: 0.6)),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: paneWidth,
              child: Material(
                color: colors.background,
                elevation: 8,
                shadowColor: Colors.black26,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: colors.border)),
                  ),
                  child: SafeArea(
                    left: false,
                    child: _activeTab == null
                        ? _TabPicker(
                            onPick: _openTab,
                            onClose: widget.onClose,
                          )
                        : Column(
                            children: [
                              _SidePaneTabBar(
                                tabs: _tabs,
                                activeTab: _activeTab!,
                                onActivate: (tab) =>
                                    setState(() => _activeTab = tab),
                                onCloseTab: _closeTab,
                                onAddTab: () => setState(() {
                                  _activeTab = null;
                                }),
                              ),
                              Expanded(child: _buildActiveContent(context)),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveContent(BuildContext context) {
    return switch (_activeTab) {
      SidePaneTabKind.review => _GitReviewPane(
          sourceId: _gitSourceId,
          changes: _changes,
          loading: _gitLoading,
          error: _gitError,
          bridgeReady: widget.bridgeReady,
          expandedPaths: _expandedPaths,
          diffCache: _diffCache,
          onSourceChanged: (source) {
            setState(() => _gitSourceId = source);
            unawaited(_loadGitChanges());
          },
          onRefresh: _loadGitChanges,
          onToggleFile: _toggleFile,
        ),
      SidePaneTabKind.terminal => _TerminalPane(
          workspaceLabel: widget.workspaceLabel,
          bridgeReady: widget.bridgeReady,
        ),
      SidePaneTabKind.browser => const _BrowserPane(),
      null => const SizedBox.shrink(),
    };
  }
}

class _GitDiffState {
  const _GitDiffState._({this.loading = false, this.diff, this.error});

  factory _GitDiffState.loading() => const _GitDiffState._(loading: true);
  factory _GitDiffState.ready(ToolDiff? diff) =>
      _GitDiffState._(diff: diff);
  factory _GitDiffState.error(String message) =>
      _GitDiffState._(error: message);

  final bool loading;
  final ToolDiff? diff;
  final String? error;
}

class _TabPicker extends StatelessWidget {
  const _TabPicker({required this.onPick, required this.onClose});

  final ValueChanged<SidePaneTabKind> onPick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, color: colors.foregroundSubtle),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.openTab,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: colors.foreground,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.chooseTabToOpen,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: colors.foregroundSubtle,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SidePaneTabButton(
                    icon: Icons.difference_outlined,
                    label: l10n.sidePaneReview,
                    onTap: () => onPick(SidePaneTabKind.review),
                  ),
                  const SizedBox(height: 8),
                  _SidePaneTabButton(
                    icon: Icons.terminal_outlined,
                    label: l10n.sidePaneTerminal,
                    onTap: () => onPick(SidePaneTabKind.terminal),
                  ),
                  const SizedBox(height: 8),
                  _SidePaneTabButton(
                    icon: Icons.language_outlined,
                    label: l10n.sidePaneBrowser,
                    onTap: () => onPick(SidePaneTabKind.browser),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SidePaneTabButton extends StatelessWidget {
  const _SidePaneTabButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: colors.foregroundSubtle),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidePaneTabBar extends StatelessWidget {
  const _SidePaneTabBar({
    required this.tabs,
    required this.activeTab,
    required this.onActivate,
    required this.onCloseTab,
    required this.onAddTab,
  });

  final List<SidePaneTabKind> tabs;
  final SidePaneTabKind activeTab;
  final ValueChanged<SidePaneTabKind> onActivate;
  final ValueChanged<SidePaneTabKind> onCloseTab;
  final VoidCallback onAddTab;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          _OutlineIconButton(
            icon: Icons.unfold_more_rounded,
            tooltip: l10n.searchTabsTooltip,
            onPressed: () {},
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              child: Row(
                children: [
                  for (final tab in tabs) ...[
                    _SidePaneTabChip(
                      tab: tab,
                      label: _tabLabel(l10n, tab),
                      active: tab == activeTab,
                      onTap: () => onActivate(tab),
                      onClose: () => onCloseTab(tab),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          _OutlineIconButton(
            icon: Icons.add_rounded,
            tooltip: l10n.addTabTooltip,
            onPressed: onAddTab,
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  String _tabLabel(AppLocalizations l10n, SidePaneTabKind tab) {
    return switch (tab) {
      SidePaneTabKind.review => l10n.sidePaneReview,
      SidePaneTabKind.terminal => l10n.sidePaneTerminal,
      SidePaneTabKind.browser => l10n.sidePaneBrowser,
    };
  }
}

class _SidePaneTabChip extends StatelessWidget {
  const _SidePaneTabChip({
    required this.tab,
    required this.label,
    required this.active,
    required this.onTap,
    required this.onClose,
  });

  final SidePaneTabKind tab;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final icon = switch (tab) {
      SidePaneTabKind.review => Icons.difference_outlined,
      SidePaneTabKind.terminal => Icons.terminal_outlined,
      SidePaneTabKind.browser => Icons.language_outlined,
    };

    return Material(
      color: active ? colors.card : colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: active ? colors.border : Colors.transparent),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: colors.foregroundSubtle),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.foreground,
                  ),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 24, height: 24),
                onPressed: onClose,
                icon: Icon(Icons.close_rounded,
                    size: 14, color: colors.foregroundSubtle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutlineIconButton extends StatelessWidget {
  const _OutlineIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(28, 28),
          padding: EdgeInsets.zero,
          side: BorderSide(color: colors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Icon(icon, size: 16, color: colors.foreground),
      ),
    );
  }
}

class _GitReviewPane extends StatelessWidget {
  const _GitReviewPane({
    required this.sourceId,
    required this.changes,
    required this.loading,
    required this.error,
    required this.bridgeReady,
    required this.expandedPaths,
    required this.diffCache,
    required this.onSourceChanged,
    required this.onRefresh,
    required this.onToggleFile,
  });

  final String sourceId;
  final List<GitChangeInfo> changes;
  final bool loading;
  final String? error;
  final bool bridgeReady;
  final Set<String> expandedPaths;
  final Map<String, _GitDiffState> diffCache;
  final ValueChanged<String> onSourceChanged;
  final VoidCallback onRefresh;
  final ValueChanged<GitChangeInfo> onToggleFile;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Row(
            children: [
              _GitSourceButton(
                sourceId: sourceId,
                onChanged: onSourceChanged,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: !bridgeReady || loading ? null : onRefresh,
                icon: loading
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: colors.foregroundSubtle,
                        ),
                      )
                    : Icon(Icons.refresh_rounded,
                        size: 16, color: colors.foreground),
                label: Text(
                  l10n.refreshTooltip,
                  style: TextStyle(fontSize: 13, color: colors.foreground),
                ),
              ),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Text(
              error!,
              style: TextStyle(fontSize: 13, color: colors.destructive),
            ),
          ),
        Expanded(
          child: !bridgeReady
              ? Center(
                  child: Text(
                    l10n.chatBridgeNotReady,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.foregroundSubtle,
                    ),
                  ),
                )
              : changes.isEmpty && !loading
                  ? Center(
                      child: Text(
                        l10n.gitReviewEmpty,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.foregroundSubtle,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: changes.length,
                      itemBuilder: (context, index) {
                        final change = changes[index];
                        final expanded = expandedPaths.contains(change.path);
                        final diffState = diffCache[change.path];
                        return _GitChangeRow(
                          change: change,
                          expanded: expanded,
                          diffState: diffState,
                          onTap: () => onToggleFile(change),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

class _GitSourceButton extends StatelessWidget {
  const _GitSourceButton({
    required this.sourceId,
    required this.onChanged,
  });

  final String sourceId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final label = sourceId == 'staged'
        ? l10n.gitSourceStaged
        : l10n.gitSourceUnstaged;

    return PopupMenuButton<String>(
      initialValue: sourceId,
      onSelected: onChanged,
      color: colors.menu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.border),
      ),
      itemBuilder: (context) => [
        PopupMenuItem(value: 'unstaged', child: Text(l10n.gitSourceUnstaged)),
        PopupMenuItem(value: 'staged', child: Text(l10n.gitSourceStaged)),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
        decoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(8),
          color: colors.input,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 13, color: colors.foreground),
            ),
            Icon(Icons.expand_more_rounded,
                size: 18, color: colors.foregroundSubtle),
          ],
        ),
      ),
    );
  }
}

class _GitChangeRow extends StatelessWidget {
  const _GitChangeRow({
    required this.change,
    required this.expanded,
    required this.diffState,
    required this.onTap,
  });

  final GitChangeInfo change;
  final bool expanded;
  final _GitDiffState? diffState;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: colors.background,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    _fileIcon(change.fileName),
                    size: 16,
                    color: colors.foregroundSubtle,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RichText(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.foreground,
                        ),
                        children: [
                          TextSpan(text: change.fileName),
                          if (change.directory.isNotEmpty)
                            TextSpan(
                              text: ' ${change.directory}',
                              style: TextStyle(
                                color: colors.foregroundSubtlest,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (change.added > 0)
                    Text(
                      '+${change.added}',
                      style: TextStyle(
                        fontSize: 13,
                        fontFamily: 'monospace',
                        color: diffAddedForeground(context),
                      ),
                    ),
                  if (change.added > 0 && change.removed > 0)
                    const SizedBox(width: 8),
                  if (change.removed > 0)
                    Text(
                      '−${change.removed}',
                      style: TextStyle(
                        fontSize: 13,
                        fontFamily: 'monospace',
                        color: diffRemovedForeground(context),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: colors.foregroundSubtle,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (expanded) _buildDiffBody(context),
      ],
    );
  }

  Widget _buildDiffBody(BuildContext context) {
    final colors = ZaiColors.of(context);
    final state = diffState;
    if (state == null || state.loading) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 1.5),
          ),
        ),
      );
    }
    if (state.error != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          state.error!,
          style: TextStyle(fontSize: 12, color: colors.destructive),
        ),
      );
    }
    final diff = state.diff;
    if (diff == null || diff.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          AppLocalizations.of(context).gitDiffUnavailable,
          style: TextStyle(fontSize: 12, color: colors.foregroundSubtle),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: ToolDiffView(diff: diff),
    );
  }

  IconData _fileIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.dart')) return Icons.code_rounded;
    if (lower.endsWith('.md')) return Icons.description_outlined;
    return Icons.insert_drive_file_outlined;
  }
}

class _TerminalPane extends StatelessWidget {
  const _TerminalPane({
    required this.workspaceLabel,
    required this.bridgeReady,
  });

  final String workspaceLabel;
  final bool bridgeReady;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    if (!bridgeReady) {
      return Center(
        child: Text(
          l10n.chatBridgeNotReady,
          style: TextStyle(fontSize: 13, color: colors.foregroundSubtle),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.border),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              l10n.terminalNativeComingSoon,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: colors.foregroundSubtle,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrowserPane extends StatelessWidget {
  const _BrowserPane();

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return ColoredBox(
      color: colors.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            l10n.browserDesktopOnly,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: colors.foregroundSubtle,
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}
