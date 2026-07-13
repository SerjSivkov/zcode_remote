import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../relay/git_service.dart';
import '../relay/model_provider_catalog.dart';
import '../relay/models/remote_task.dart';
import '../relay/relay_client.dart';
import '../relay/task_factory.dart';
import '../relay/workspace_composer_session.dart';
import '../theme/zai_colors.dart';
import '../widgets/composer_context_bar.dart';
import 'chat_screen.dart';

/// Draft "Task chat" screen matching web remote empty-chat UI.
///
/// Creates the desktop task via RPC when the user sends the first message.
class NewChatScreen extends StatefulWidget {
  const NewChatScreen({
    super.key,
    required this.relay,
    required this.workspacePath,
    required this.workspaceLabel,
    required this.workspaceKind,
    this.workspaces = const [],
    this.onCreated,
  });

  final RelayClient relay;
  final String workspacePath;
  final String workspaceLabel;
  final String workspaceKind;
  final List<RemoteWorkspace> workspaces;
  final VoidCallback? onCreated;

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _sending = false;
  String? _error;

  late String _workspacePath = widget.workspacePath;
  late String _workspaceLabel = widget.workspaceLabel;
  late String _workspaceKind = widget.workspaceKind;
  String? _workspaceIdentity;

  late WorkspaceComposerSession _composerSession;

  AgentMode _mode = AgentMode.yolo;
  ThoughtLevel _thoughtLevel = ThoughtLevel.medium;
  ModelSelection? _model;

  List<ModelProviderInfo> _providers = const [];
  bool _modelsLoading = false;
  bool _modelsLoaded = false;
  String? _modelsError;

  List<GitBranchInfo> _branches = const [];
  String? _currentBranch;
  bool _branchesLoading = false;
  String? _branchesError;
  Future<void>? _branchesInFlight;

  GitService get _git =>
      GitService(widget.relay, session: _composerSession);

  ModelProviderCatalog get _modelCatalog =>
      ModelProviderCatalog(widget.relay, session: _composerSession);

  TaskFactory get _taskFactory =>
      TaskFactory(widget.relay, session: _composerSession);

  @override
  void initState() {
    super.initState();
    _workspaceIdentity = _identityForPath(widget.workspacePath);
    _composerSession = _createComposerSession();
    unawaited(_bootstrapComposer());
  }

  @override
  void dispose() {
    _composerSession.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  WorkspaceComposerSession _createComposerSession() {
    return WorkspaceComposerSession(
      relay: widget.relay,
      workspacePath: _workspacePath,
      workspaceIdentity: _workspaceIdentity,
    );
  }

  String? _identityForPath(String path) {
    for (final workspace in _availableWorkspaces) {
      if (workspace.workspacePath == path) {
        return _identityForWorkspace(workspace);
      }
    }
    return null;
  }

  String? _identityForWorkspace(RemoteWorkspace workspace) {
    final identity = workspace.workspaceIdentity?.trim();
    if (identity != null && identity.isNotEmpty) return identity;
    return null;
  }

  Future<void> _bootstrapComposer() async {
    try {
      await _composerSession.ensureReady();
      await Future.wait([
        _ensureModelsLoaded(),
        _loadBranches(),
      ]);
    } catch (e) {
      if (!mounted) return;
      _showBranchError(e.toString());
    }
  }

  void _resetComposerSession() {
    _composerSession.dispose();
    _composerSession = _createComposerSession();
  }

  List<RemoteWorkspace> get _availableWorkspaces {
    if (widget.workspaces.isNotEmpty) return widget.workspaces;
    return [
      RemoteWorkspace(
        label: _workspaceLabel,
        workspacePath: _workspacePath,
        kind: _workspaceKind,
      ),
    ];
  }

  void _insertToken(String token) {
    final text = _controller.text;
    final selection = _controller.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final next = text.replaceRange(start, end, token);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    _focusNode.requestFocus();
    setState(() {});
  }

  Future<void> _selectWorkspace(RemoteWorkspace workspace) async {
    if (workspace.workspacePath == _workspacePath) return;
    setState(() {
      _workspacePath = workspace.workspacePath;
      _workspaceLabel = workspace.label.isEmpty
          ? workspace.workspacePath.split('/').last
          : workspace.label;
      _workspaceKind = workspace.kind;
      _workspaceIdentity = _identityForWorkspace(workspace);
      _model = null;
      _providers = const [];
      _modelsLoaded = false;
      _modelsLoading = false;
      _modelsError = null;
      _branches = const [];
      _currentBranch = null;
      _branchesError = null;
    });
    _resetComposerSession();
    await _bootstrapComposer();
  }

  Future<void> _ensureModelsLoaded({bool force = false}) async {
    if ((_modelsLoaded && !force) || _modelsLoading) return;
    setState(() {
      _modelsLoading = true;
      _modelsError = null;
    });
    try {
      final snapshot = await _modelCatalog.load(
        workspacePath: _workspacePath,
      );
      if (!mounted) return;
      setState(() {
        _providers = snapshot.providers;
        _modelsLoaded = true;
        _modelsLoading = false;
        _modelsError = snapshot.loadError;
        if (snapshot.mode != null) _mode = snapshot.mode!;
        if (snapshot.thoughtLevel != null) {
          _thoughtLevel = snapshot.thoughtLevel!;
        }
        if (snapshot.selectedModel != null) {
          _model = snapshot.selectedModel;
        } else if (_model == null && snapshot.providers.isNotEmpty) {
          final first = snapshot.providers.first;
          _model = ModelSelection(
            providerId: first.id,
            providerName: first.name,
            modelId: first.modelIds.first,
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _modelsLoading = false;
        _modelsLoaded = true;
        _modelsError = e.toString();
      });
    }
  }

  void _showBranchError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _loadBranches({bool force = false}) {
    if (!force && _branchesInFlight != null) {
      return _branchesInFlight!;
    }
    final future = _loadBranchesImpl();
    _branchesInFlight = future;
    return future.whenComplete(() {
      if (identical(_branchesInFlight, future)) {
        _branchesInFlight = null;
      }
    });
  }

  Future<void> _loadBranchesImpl() async {
    setState(() {
      _branchesLoading = true;
      _branchesError = null;
    });
    try {
      await _composerSession.ensureReady();
      final result = await _git.getLocalBranches(
        workspacePath: _workspacePath,
      );
      if (!mounted) return;
      setState(() {
        _branches = result.branches;
        _currentBranch = result.effectiveCurrent;
        _branchesLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final message = e.toString();
      setState(() {
        _branchesLoading = false;
        _branchesError = message;
      });
      _showBranchError(message);
    }
  }

  Future<void> _switchBranch(String name) async {
    if (name == _currentBranch) return;
    setState(() {
      _branchesLoading = true;
      _branchesError = null;
    });
    try {
      await _git.switchBranch(
        workspacePath: _workspacePath,
        targetBranchName: name,
      );
      if (!mounted) return;
      await _loadBranches(force: true);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString();
      setState(() {
        _branchesLoading = false;
        _branchesError = message;
      });
      _showBranchError(message);
    }
  }

  Future<void> _createBranch() async {
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => const _CreateBranchDialog(),
    );
    final branchName = name?.trim() ?? '';
    if (branchName.isEmpty || !mounted) return;

    setState(() {
      _branchesLoading = true;
      _branchesError = null;
    });
    try {
      await _git.createBranchAndSwitch(
        workspacePath: _workspacePath,
        branchName: branchName,
      );
      if (!mounted) return;
      await _loadBranches(force: true);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString();
      setState(() {
        _branchesLoading = false;
        _branchesError = message;
      });
      _showBranchError(message);
    }
  }

  void _openGitGraph() {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.gitGraphComingSoon)),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final task = await _taskFactory.createAndOptionallyPrompt(
        workspacePath: _workspacePath,
        workspaceLabel: _workspaceLabel,
        workspaceKind: _workspaceKind,
        workspaceIdentity: _workspaceIdentity,
        prompt: text,
        mode: _mode.id,
        thoughtLevel: _thoughtLevel.id,
        model: _model?.wireValue,
      );
      widget.onCreated?.call();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            relay: widget.relay,
            task: task,
            workspaceIdentity: _workspaceIdentity,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final canSend = _controller.text.trim().isNotEmpty && !_sending;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            _NewChatHeader(
              title: l10n.taskChatTitle,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _EmptyHero(
                greeting: l10n.newChatGreeting,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.destructive,
                    height: 1.35,
                  ),
                ),
              ),
            _Composer(
              workspaceLabel: _workspaceLabel,
              workspacePath: _workspacePath,
              workspaces: _availableWorkspaces,
              currentBranch: _currentBranch,
              branches: _branches,
              branchesLoading: _branchesLoading,
              branchesError: _branchesError,
              controller: _controller,
              focusNode: _focusNode,
              sending: _sending,
              canSend: canSend,
              placeholder: l10n.chatPlaceholderNewTask,
              mode: _mode,
              thoughtLevel: _thoughtLevel,
              model: _model,
              providers: _providers,
              modelsLoading: _modelsLoading,
              modelsError: _modelsError,
              onChanged: (_) => setState(() {}),
              onSend: _send,
              onInsertToken: _insertToken,
              onModeChanged: (mode) => setState(() => _mode = mode),
              onThoughtLevelChanged: (level) =>
                  setState(() => _thoughtLevel = level),
              onModelChanged: (model) => setState(() => _model = model),
              onOpenModelPicker: _ensureModelsLoaded,
              onWorkspaceSelected: _selectWorkspace,
              onOpenBranches: _loadBranches,
              onBranchSelected: _switchBranch,
              onCreateBranch: _createBranch,
              onGitGraph: _openGitGraph,
            ),
          ],
        ),
      ),
    );
  }
}

class _NewChatHeader extends StatelessWidget {
  const _NewChatHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: colors.header,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: AppLocalizations.of(context).backTooltip,
            onPressed: onBack,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            icon: Icon(
              Icons.arrow_back_rounded,
              size: 18,
              color: colors.foreground,
            ),
          ),
          Expanded(
            child: Text(
              title,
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
    );
  }
}

class _EmptyHero extends StatelessWidget {
  const _EmptyHero({required this.greeting});

  final String greeting;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_mosaic_outlined,
              size: 72,
              color: colors.foregroundSubtlest.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 20),
            Text(
              greeting,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: colors.foreground,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.workspaceLabel,
    required this.workspacePath,
    required this.workspaces,
    required this.currentBranch,
    required this.branches,
    required this.branchesLoading,
    required this.branchesError,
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
    required this.onInsertToken,
    required this.onModeChanged,
    required this.onThoughtLevelChanged,
    required this.onModelChanged,
    required this.onOpenModelPicker,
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
  final ValueChanged<String> onInsertToken;
  final ValueChanged<AgentMode> onModeChanged;
  final ValueChanged<ThoughtLevel> onThoughtLevelChanged;
  final ValueChanged<ModelSelection> onModelChanged;
  final Future<void> Function() onOpenModelPicker;
  final ValueChanged<RemoteWorkspace> onWorkspaceSelected;
  final Future<void> Function() onOpenBranches;
  final ValueChanged<String> onBranchSelected;
  final VoidCallback onCreateBranch;
  final VoidCallback onGitGraph;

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
              ComposerContextBar(
                workspaceLabel: workspaceLabel,
                workspacePath: workspacePath,
                workspaces: workspaces,
                currentBranch: currentBranch,
                branches: branches,
                branchesLoading: branchesLoading,
                branchesError: branchesError,
                enabled: !sending,
                onWorkspaceSelected: onWorkspaceSelected,
                onOpenBranches: onOpenBranches,
                onBranchSelected: onBranchSelected,
                onCreateBranch: onCreateBranch,
                onGitGraph: onGitGraph,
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Row(
            children: [
              _AddContextButton(
                enabled: !sending,
                onInsertToken: onInsertToken,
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
              _SendButton(
                canSend: canSend,
                sending: sending,
                onSend: onSend,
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
  });

  final bool enabled;
  final ValueChanged<String> onInsertToken;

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

enum _ContextAction { mention, session, command }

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
    required this.onSend,
  });

  final bool canSend;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Tooltip(
      message: l10n.sendMessage,
      child: SizedBox(
        width: 28,
        height: 28,
        child: Material(
          color: canSend
              ? colors.primary
              : colors.primary.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: canSend ? onSend : null,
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
                      Icons.arrow_upward_rounded,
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

class _CreateBranchDialog extends StatefulWidget {
  const _CreateBranchDialog();

  @override
  State<_CreateBranchDialog> createState() => _CreateBranchDialogState();
}

class _CreateBranchDialogState extends State<_CreateBranchDialog> {
  late final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);

    return AlertDialog(
      backgroundColor: colors.menu,
      title: Text(
        l10n.createAndSwitchBranch,
        style: TextStyle(fontSize: 15, color: colors.foreground),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        style: TextStyle(fontSize: 14, color: colors.foreground),
        decoration: InputDecoration(
          hintText: l10n.newBranchNameHint,
          hintStyle: TextStyle(color: colors.foregroundSubtlest),
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(l10n.createAction),
        ),
      ],
    );
  }
}
