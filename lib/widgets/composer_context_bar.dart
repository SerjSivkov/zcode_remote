import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../relay/git_service.dart';
import '../relay/models/remote_task.dart';
import '../theme/zai_colors.dart';

double _pickerSheetHeight(BuildContext context) {
  final media = MediaQuery.of(context);
  final available = media.size.height -
      media.padding.top -
      media.viewInsets.bottom -
      24;
  return available.clamp(280, media.size.height * 0.55).toDouble();
}

Widget _pickerSheetFrame({
  required BuildContext context,
  required Widget child,
}) {
  return Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SizedBox(
      height: _pickerSheetHeight(context),
      child: child,
    ),
  );
}

/// Top row of the composer: workspace picker + git branch switcher.
class ComposerContextBar extends StatelessWidget {
  const ComposerContextBar({
    super.key,
    required this.workspaceLabel,
    required this.workspacePath,
    required this.workspaces,
    required this.currentBranch,
    required this.branches,
    required this.branchesLoading,
    required this.branchesError,
    required this.enabled,
    required this.onWorkspaceSelected,
    required this.onOpenBranches,
    required this.onBranchSelected,
    required this.onCreateBranch,
    required this.onGitGraph,
  });

  final String workspaceLabel;
  final String workspacePath;
  final List<RemoteWorkspace> workspaces;
  final String? currentBranch;
  final List<GitBranchInfo> branches;
  final bool branchesLoading;
  final String? branchesError;
  final bool enabled;
  final ValueChanged<RemoteWorkspace> onWorkspaceSelected;
  final Future<void> Function() onOpenBranches;
  final ValueChanged<String> onBranchSelected;
  final VoidCallback onCreateBranch;
  final VoidCallback onGitGraph;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: _WorkspacePickerButton(
              label: workspaceLabel,
              workspacePath: workspacePath,
              workspaces: workspaces,
              enabled: enabled,
              onSelected: onWorkspaceSelected,
            ),
          ),
          _GitBranchButton(
            currentBranch: currentBranch,
            branches: branches,
            loading: branchesLoading,
            error: branchesError,
            enabled: enabled,
            onOpen: onOpenBranches,
            onSelected: onBranchSelected,
            onCreateBranch: onCreateBranch,
            onGitGraph: onGitGraph,
          ),
        ],
      );
  }
}

class _WorkspacePickerButton extends StatelessWidget {
  const _WorkspacePickerButton({
    required this.label,
    required this.workspacePath,
    required this.workspaces,
    required this.enabled,
    required this.onSelected,
  });

  final String label;
  final String workspacePath;
  final List<RemoteWorkspace> workspaces;
  final bool enabled;
  final ValueChanged<RemoteWorkspace> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Tooltip(
      message: l10n.chooseWorkspaceTooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: !enabled ? null : () => _openWorkspaceMenu(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.folder_outlined,
                size: 16,
                color: colors.foregroundSubtle,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: colors.foreground,
                  ),
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 14,
                color: colors.foregroundSubtle,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openWorkspaceMenu(BuildContext context) async {
    final colors = ZaiColors.of(context);
    final selected = await showModalBottomSheet<RemoteWorkspace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.menu,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => _WorkspacePickerSheet(
        workspacePath: workspacePath,
        workspaces: workspaces,
      ),
    );
    if (selected != null) {
      onSelected(selected);
    }
  }
}

class _WorkspacePickerSheet extends StatefulWidget {
  const _WorkspacePickerSheet({
    required this.workspacePath,
    required this.workspaces,
  });

  final String workspacePath;
  final List<RemoteWorkspace> workspaces;

  @override
  State<_WorkspacePickerSheet> createState() => _WorkspacePickerSheetState();
}

class _WorkspacePickerSheetState extends State<_WorkspacePickerSheet> {
  late final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final q = _query.text.trim().toLowerCase();
    final filtered = widget.workspaces.where((w) {
      if (q.isEmpty) return true;
      return w.label.toLowerCase().contains(q) ||
          w.workspacePath.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: _pickerSheetFrame(
        context: context,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: TextField(
                controller: _query,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 13,
                  color: colors.foreground,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l10n.searchWorkspacesHint,
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtlest,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: colors.foregroundSubtlest,
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 32,
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
            Divider(height: 1, color: colors.border),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(4),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final ws = filtered[index];
                  final selected = ws.workspacePath == widget.workspacePath;
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.folder_outlined,
                      size: 16,
                      color: colors.foregroundSubtle,
                    ),
                    title: Text(
                      ws.label.isEmpty ? ws.workspacePath : ws.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.foreground,
                      ),
                    ),
                    trailing: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: colors.foregroundSubtle,
                          )
                        : null,
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(context).pop(ws);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Result from the branch picker bottom sheet.
sealed class BranchPickerResult {}

final class BranchPickerSelection extends BranchPickerResult {
  BranchPickerSelection(this.name);
  final String name;
}

final class BranchPickerCreate extends BranchPickerResult {}

final class BranchPickerGitGraph extends BranchPickerResult {}

class _GitBranchButton extends StatelessWidget {
  const _GitBranchButton({
    required this.currentBranch,
    required this.branches,
    required this.loading,
    required this.error,
    required this.enabled,
    required this.onOpen,
    required this.onSelected,
    required this.onCreateBranch,
    required this.onGitGraph,
  });

  final String? currentBranch;
  final List<GitBranchInfo> branches;
  final bool loading;
  final String? error;
  final bool enabled;
  final Future<void> Function() onOpen;
  final ValueChanged<String> onSelected;
  final VoidCallback onCreateBranch;
  final VoidCallback onGitGraph;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Tooltip(
      message: error != null
          ? error!
          : currentBranch == null || currentBranch!.isEmpty
              ? l10n.switchGitBranchTooltip
              : '${l10n.switchGitBranchTooltip}: $currentBranch',
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: !enabled
            ? null
            : () async {
                await onOpen();
                if (!context.mounted) return;
                await _openBranchMenu(context);
              },
        child: SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: loading
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: colors.foregroundSubtle,
                    ),
                  )
                : Icon(
                    Icons.account_tree_outlined,
                    size: 16,
                    color: error != null
                        ? colors.destructive
                        : colors.foregroundSubtle,
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _openBranchMenu(BuildContext context) async {
    final colors = ZaiColors.of(context);
    final result = await showModalBottomSheet<BranchPickerResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.menu,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => _BranchPickerSheet(
        currentBranch: currentBranch,
        branches: branches,
        error: error,
      ),
    );

    switch (result) {
      case BranchPickerSelection(:final name):
        onSelected(name);
      case BranchPickerCreate():
        onCreateBranch();
      case BranchPickerGitGraph():
        onGitGraph();
      case null:
        break;
    }
  }
}

class _BranchPickerSheet extends StatefulWidget {
  const _BranchPickerSheet({
    required this.currentBranch,
    required this.branches,
    required this.error,
  });

  final String? currentBranch;
  final List<GitBranchInfo> branches;
  final String? error;

  @override
  State<_BranchPickerSheet> createState() => _BranchPickerSheetState();
}

class _BranchPickerSheetState extends State<_BranchPickerSheet> {
  late final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final q = _query.text.trim().toLowerCase();
    final filtered = widget.branches.where((b) {
      if (q.isEmpty) return true;
      return b.name.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: _pickerSheetFrame(
        context: context,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: TextField(
                controller: _query,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 13,
                  color: colors.foreground,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l10n.searchBranchesHint,
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtlest,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: colors.foregroundSubtlest,
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 32,
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
            Divider(height: 1, color: colors.border),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                children: [
                  if (widget.error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                      child: Text(
                        widget.error!,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.destructive,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                    child: Text(
                      l10n.branchesSectionTitle,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: colors.foregroundSubtle,
                      ),
                    ),
                  ),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          l10n.noBranchesAvailable,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.foregroundSubtle,
                          ),
                        ),
                      ),
                    )
                  else
                    ...filtered.map((branch) {
                      final selected = branch.isCurrent ||
                          branch.name == widget.currentBranch;
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.account_tree_outlined,
                          size: 16,
                          color: colors.foregroundSubtle,
                        ),
                        title: Text(
                          branch.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: colors.foreground,
                          ),
                        ),
                        trailing: selected
                            ? Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: colors.foregroundSubtle,
                              )
                            : null,
                        onTap: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          Navigator.of(context)
                              .pop(BranchPickerSelection(branch.name));
                        },
                      );
                    }),
                  Divider(height: 1, color: colors.border),
                  ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.add_rounded,
                      size: 16,
                      color: colors.foregroundSubtle,
                    ),
                    title: Text(
                      l10n.createAndSwitchBranch,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.foreground,
                      ),
                    ),
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(context).pop(BranchPickerCreate());
                    },
                  ),
                  ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.hub_outlined,
                      size: 16,
                      color: colors.foregroundSubtle,
                    ),
                    title: Text(
                      l10n.gitGraph,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.foreground,
                      ),
                    ),
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(context).pop(BranchPickerGitGraph());
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
