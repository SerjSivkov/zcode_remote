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
import '../utils/message_timestamp.dart';
import '../widgets/chat_composer.dart';
import '../widgets/composer_context_bar.dart';
import '../widgets/workspace_transition_overlay.dart';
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

  bool _switchingWorkspace = false;

  Future<void> _bootstrapComposer() async {
    setState(() => _switchingWorkspace = true);
    try {
      await _composerSession.ensureReady();
      await Future.wait([
        _ensureModelsLoaded(),
        _loadBranches(),
      ]);
    } catch (e) {
      if (!mounted) return;
      _showBranchError(e.toString());
    } finally {
      if (mounted) setState(() => _switchingWorkspace = false);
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
    if (resolveComposerFocusPolicy(
          autoFocusEnabled: true,
          disabled: false,
        ) != ComposerFocusPolicy.skip) {
      _focusNode.requestFocus();
    }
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
            workspaces: widget.workspaces,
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
        child: Stack(
          children: [
            Column(
              children: [
            _NewChatHeader(
              title: l10n.taskChatTitle,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _EmptyHero(
                greeting: timeOfDayGreeting(l10n),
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
            ChatComposer(
              header: ComposerContextBar(
                workspaceLabel: _workspaceLabel,
                workspacePath: _workspacePath,
                workspaces: _availableWorkspaces,
                currentBranch: _currentBranch,
                branches: _branches,
                branchesLoading: _branchesLoading,
                branchesError: _branchesError,
                enabled: !_sending,
                onWorkspaceSelected: _selectWorkspace,
                onOpenBranches: _loadBranches,
                onBranchSelected: _switchBranch,
                onCreateBranch: _createBranch,
                onGitGraph: _openGitGraph,
              ),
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
            ),
              ],
            ),
            if (_switchingWorkspace)
              const WorkspaceTransitionOverlay(),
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
