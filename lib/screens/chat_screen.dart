import 'dart:async';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../l10n/app_localizations.dart';
import '../l10n/locale_controller.dart';
import '../data/bookmark_store.dart';
import '../relay/attachment_upload.dart';
import '../relay/chat_cubit.dart';
import '../relay/conversation_commands.dart';
import '../relay/conversation_share.dart';
import '../relay/model_provider_catalog.dart';
import '../relay/git_service.dart';
import '../relay/models/chat_message.dart';
import '../relay/models/remote_task.dart';
import '../relay/relay_client.dart';
import '../relay/task_service.dart';
import '../theme/display_preferences.dart';
import '../theme/web_ui_preferences.dart';
import '../theme/theme_controller.dart';
import '../theme/zai_colors.dart';
import '../utils/markdown.dart';
import '../utils/message_timestamp.dart';
import '../utils/task_feedback_template.dart';
import '../widgets/chat_composer.dart';
import '../widgets/git_graph_dialog.dart';
import '../widgets/chat_message_action_bar.dart';
import '../widgets/chat_side_pane.dart';
import '../widgets/chat_task_menu.dart';
import '../widgets/message_queue_panel.dart';
import '../widgets/todo_steps_card.dart';
import '../widgets/virtualized_tool_output.dart';
import '../widgets/pending_interaction_banner.dart';
import '../widgets/activity_status_card.dart';
import '../widgets/composer_context_bar.dart';
import '../widgets/lucide_icon.dart';
import '../widgets/tool_diff_view.dart';
import 'new_chat_screen.dart';

/// Native chat view for a single task: renders the message history (text,
/// reasoning, tool calls) streamed over the RPC bridge, and refreshes live.
class ChatScreen extends StatelessWidget {
  const ChatScreen({
    super.key,
    required this.relay,
    required this.task,
    this.workspaceIdentity,
    this.workspaces = const [],
  });

  final RelayClient relay;
  final RemoteTask task;
  final String? workspaceIdentity;
  final List<RemoteWorkspace> workspaces;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ChatCubit(
        relay: relay,
        task: task,
        workspaceIdentity: workspaceIdentity,
      )..start(),
      child: _ChatView(
        relay: relay,
        task: task,
        workspaceIdentity: workspaceIdentity,
        workspaces: workspaces,
      ),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView({
    required this.relay,
    required this.task,
    this.workspaceIdentity,
    this.workspaces = const [],
  });

  final RelayClient relay;
  final RemoteTask task;
  final String? workspaceIdentity;
  final List<RemoteWorkspace> workspaces;

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final _composerController = TextEditingController();
  final _composerFocus = FocusNode();
  bool _sending = false;
  bool _stopping = false;
  String _deliveryMode = 'sendNow';
  bool _queueConfirming = false;
  final List<QueuedMessage> _queuedMessages = [];
  final List<String> _attachmentNames = [];
  final List<String> _attachmentRefs = [];
  final Set<String> _bookmarks = {};
  String _chatQuery = '';
  bool _searchOpen = false;
  final Map<String, double> _attachmentProgress = {};
  bool _respondingToInteraction = false;
  String? _composerError;

  AgentMode _mode = AgentMode.yolo;
  ThoughtLevel _thoughtLevel = ThoughtLevel.medium;
  ModelSelection? _model;
  List<ModelProviderInfo> _providers = const [];
  bool _modelsLoading = false;
  bool _modelsLoaded = false;
  String? _modelsError;
  bool _sidePaneOpen = false;
  SidePaneTabKind? _sidePaneInitialTab;

  late String _displayTitle;
  late bool _pinned;
  String? _taskSessionPath;
  String? _taskLogPath;
  bool _taskPathsLoading = false;
  bool _composerSettingsDirty = false;

  late final String _workspacePath = widget.task.workspacePath;
  late final String _workspaceLabel = widget.task.workspaceLabel.isEmpty
      ? _basename(widget.task.workspacePath)
      : widget.task.workspaceLabel;

  List<GitBranchInfo> _branches = const [];
  String? _currentBranch;
  bool _branchesLoading = false;
  String? _branchesError;
  Future<void>? _branchesInFlight;

  GitService _git(ChatCubit cubit) =>
      GitService(widget.relay, call: cubit.bridgeCall);

  TaskService _taskService(ChatCubit cubit) =>
      TaskService(widget.relay, call: cubit.bridgeCall);

  List<RemoteWorkspace> get _availableWorkspaces {
    if (widget.workspaces.isNotEmpty) return widget.workspaces;
    final task = widget.task;
    return [
      RemoteWorkspace(
        label: _workspaceLabel,
        workspacePath: task.workspacePath,
        kind: task.workspaceKind,
        workspaceIdentity: widget.workspaceIdentity,
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _displayTitle = widget.task.title;
    _pinned = widget.task.pinned;
  }

  @override
  void dispose() {
    _composerController.dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  Future<void> _ensureModelsLoaded({bool force = false}) async {
    if ((_modelsLoaded && !force) || _modelsLoading) return;
    if (!mounted) return;
    final cubit = context.read<ChatCubit>();
    setState(() {
      _modelsLoading = true;
      _modelsError = null;
    });
    try {
      final snapshot = await cubit.loadComposerSettings();
      if (!mounted) return;
      setState(() {
        _providers = snapshot.providers;
        _modelsLoaded = true;
        _modelsLoading = false;
        _modelsError = snapshot.loadError;
        if (snapshot.mode != null && !_composerSettingsDirty) {
          _mode = snapshot.mode!;
        }
        if (snapshot.thoughtLevel != null && !_composerSettingsDirty) {
          _thoughtLevel = snapshot.thoughtLevel!;
        }
        if (snapshot.selectedModel != null && !_composerSettingsDirty) {
          _model = snapshot.selectedModel;
        } else if (snapshot.selectedModel != null && _model == null) {
          _model = snapshot.selectedModel;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _modelsLoading = false;
        _composerError = e.toString();
        _modelsError = e.toString();
      });
    }
  }

  void _insertToken(String token) {
    final text = _composerController.text;
    final selection = _composerController.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final next = text.replaceRange(start, end, token);
    _composerController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    if (resolveComposerFocusPolicy(
          autoFocusEnabled: true,
          disabled: false,
        ) != ComposerFocusPolicy.skip) {
      _composerFocus.requestFocus();
    }
    setState(() {});
  }

  Future<void> _sendFollowUp() async {
    final text = _composerController.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _composerError = null;
    });

    try {
      if (_deliveryMode == 'enqueue' && _queuedMessages.isNotEmpty) {
        setState(() => _queueConfirming = true);
        return;
      }
      final cubit = context.read<ChatCubit>();
      if (_deliveryMode == 'enqueue') {
        final bridge = cubit.bridgeForAttachments;
        if (bridge == null) throw StateError(AppLocalizations.of(context).chatBridgeNotReady);
        await ConversationCommandService(
          bridge: bridge,
          workspacePath: _workspacePath,
          workspaceIdentity: widget.workspaceIdentity,
          sessionId: widget.task.taskId,
        ).sendTextWithDelivery(text, delivery: 'queue');
        if (!mounted) return;
        setState(() {
          _queuedMessages.add(QueuedMessage(
            queueItemId: 'local_${DateTime.now().microsecondsSinceEpoch}',
            text: text,
            delivery: 'queue',
          ));
          _composerController.clear();
          _sending = false;
        });
        return;
      }
      await cubit.sendFollowUp(
            content: text,
            mode: _composerSettingsDirty ? _mode.id : null,
            thoughtLevel:
                _composerSettingsDirty ? _thoughtLevel.id : null,
            model: _composerSettingsDirty ? _model?.wireValue : null,
          );
      if (!mounted) return;
      _composerController.clear();
      setState(() {
        _sending = false;
        _composerSettingsDirty = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _composerError = e.toString();
      });
      // Roll back optimistic message on failure.
      context.read<ChatCubit>().refresh();
    }
  }

  Future<void> _runQueuedItem(String queueItemId) async {
    try {
      await ConversationCommandService(
        bridge: context.read<ChatCubit>().bridgeForAttachments!,
        workspacePath: _workspacePath,
        workspaceIdentity: widget.workspaceIdentity,
        sessionId: widget.task.taskId,
      ).runQueueItem(queueItemId);
      if (!mounted) return;
      setState(() =>
          _queuedMessages.removeWhere((e) => e.queueItemId == queueItemId));
    } catch (e) {
      if (mounted) _showBranchError(e.toString());
    }
  }

  Future<void> _removeQueuedItem(String queueItemId) async {
    try {
      await ConversationCommandService(
        bridge: context.read<ChatCubit>().bridgeForAttachments!,
        workspacePath: _workspacePath,
        workspaceIdentity: widget.workspaceIdentity,
        sessionId: widget.task.taskId,
      ).removeQueueItem(queueItemId);
      if (!mounted) return;
      setState(() =>
          _queuedMessages.removeWhere((e) => e.queueItemId == queueItemId));
    } catch (e) {
      if (mounted) _showBranchError(e.toString());
    }
  }

  Future<void> _editQueuedItem(QueuedMessage item) async {
    final edited = await showDialog<String>(
      context: context,
      builder: (_) => _EditRequestDialog(initialText: item.text),
    );
    if (edited == null || edited.trim().isEmpty || !mounted) return;
    try {
      await ConversationCommandService(
        bridge: context.read<ChatCubit>().bridgeForAttachments!,
        workspacePath: _workspacePath,
        workspaceIdentity: widget.workspaceIdentity,
        sessionId: widget.task.taskId,
      ).editQueueItem(queueItemId: item.queueItemId, newText: edited.trim());
      if (!mounted) return;
      setState(() {
        final i = _queuedMessages.indexWhere(
          (e) => e.queueItemId == item.queueItemId,
        );
        if (i >= 0) {
          _queuedMessages[i] = QueuedMessage(
            queueItemId: item.queueItemId,
            text: edited.trim(),
            delivery: item.delivery,
          );
        }
      });
    } catch (e) {
      if (mounted) _showBranchError(e.toString());
    }
  }

  Future<void> _toggleBookmark(String messageId) async {
    final prefs = await SharedPreferences.getInstance();
    await BookmarkStore(prefs).toggle(widget.task.taskId, messageId);
    if (!mounted) return;
    setState(() {
      if (_bookmarks.contains(messageId)) {
        _bookmarks.remove(messageId);
      } else {
        _bookmarks.add(messageId);
      }
    });
  }

  Future<void> _shareConversation() async {
    final bridge = context.read<ChatCubit>().bridgeForAttachments;
    if (bridge == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ConversationShareSheet(
        service: ConversationShareService(
          bridge: bridge,
          workspacePath: _workspacePath,
          workspaceIdentity: widget.workspaceIdentity,
          sessionId: widget.task.taskId,
        ),
        defaultTitle: _displayTitle.isEmpty
            ? AppLocalizations.of(context).untitledTask
            : _displayTitle,
      ),
    );
  }

  Future<void> _pickAttachment(
    String path,
    String name,
    String mime,
  ) async {
    final file = File(path);
    if (!file.existsSync()) {
      _showBranchError('File not found: $path');
      return;
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > attachmentMaxBytes) {
      _showBranchError(AppLocalizations.of(context).chatAttachmentTooLarge);
      return;
    }
    final cubit = context.read<ChatCubit>();
    final bridge = cubit.bridgeForAttachments;
    if (bridge == null) {
      _showBranchError(AppLocalizations.of(context).chatBridgeNotReady);
      return;
    }
    try {
      final ref = await AttachmentUploadService(
        bridge: bridge,
        workspacePath: _workspacePath,
        workspaceIdentity: widget.workspaceIdentity,
        sessionId: widget.task.taskId,
      ).upload(
        bytes: bytes,
        fileName: name,
        mime: mime,
        onProgress: (uploaded, total) {
          if (!mounted || total <= 0) return;
          setState(() => _attachmentProgress[name] = uploaded / total);
        },
      );
      if (!mounted) return;
      setState(() {
        _attachmentNames.add(name);
        _attachmentRefs.add(ref.ref);
        _attachmentProgress.remove(name);
      });
    } catch (e) {
      if (!mounted) return;
      _showBranchError(
        '${AppLocalizations.of(context).chatAttachmentUploadFailed}: $e',
      );
    }
  }

  Future<void> _stopGeneration() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    try {
      final ok = await context.read<ChatCubit>().stopGeneration();
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).chatStopFailed)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _stopping = false);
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
    final cubit = context.read<ChatCubit>();
    setState(() {
      _branchesLoading = true;
      _branchesError = null;
    });
    try {
      final result = await _git(cubit).getLocalBranches(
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
    final cubit = context.read<ChatCubit>();
    setState(() {
      _branchesLoading = true;
      _branchesError = null;
    });
    try {
      await _git(cubit).switchBranch(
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

    final cubit = context.read<ChatCubit>();
    setState(() {
      _branchesLoading = true;
      _branchesError = null;
    });
    try {
      await _git(cubit).createBranchAndSwitch(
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
    final cubit = context.read<ChatCubit>();
    final bridge = cubit.bridgeForAttachments;
    if (bridge == null) return;
    showDialog<void>(
      context: context,
      builder: (_) => GitGraphDialog(
        service: GitGraphService(bridge),
        workspacePath: _workspacePath,
        git: _git(cubit),
      ),
    );
  }

  Future<void> _selectWorkspace(RemoteWorkspace workspace) async {
    if (workspace.workspacePath == _workspacePath) return;
    final label = workspace.label.isEmpty
        ? _basename(workspace.workspacePath)
        : workspace.label;
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => NewChatScreen(
          relay: widget.relay,
          workspacePath: workspace.workspacePath,
          workspaceLabel: label,
          workspaceKind: workspace.kind,
          workspaces: _availableWorkspaces,
        ),
      ),
    );
  }

  Future<void> _loadBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = BookmarkStore(prefs).load(widget.task.taskId);
    if (!mounted) return;
    setState(() => _bookmarks.addAll(ids));
  }

  Future<void> _loadTaskPaths() async {
    if (!mounted) return;
    final cubit = context.read<ChatCubit>();
    if (cubit.state.status != ChatStatus.live) return;
    setState(() => _taskPathsLoading = true);
    final task = widget.task;
    final service = _taskService(cubit);
    try {
      final session = await service.getTaskSessionFilePath(
        taskId: task.taskId,
        workspacePath: _workspacePath,
        workspaceIdentity: widget.workspaceIdentity,
      );
      final log = await service.getTaskNativeSessionLogFile(
        taskId: task.taskId,
        workspacePath: _workspacePath,
        workspaceIdentity: widget.workspaceIdentity,
      );
      if (!mounted) return;
      setState(() {
        _taskSessionPath = session.path;
        _taskLogPath = log.path;
        _taskPathsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _taskPathsLoading = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _copyLabelledText(String label, String? value) async {
    final text = value?.trim();
    if (text == null || text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _showSnack(AppLocalizations.of(context).copiedLabel(label));
  }

  Future<void> _pinTask() async {
    final cubit = context.read<ChatCubit>();
    final nextPinned = !_pinned;
    try {
      await _taskService(cubit).setTaskPinned(
        taskId: widget.task.taskId,
        workspacePath: _workspacePath,
        pinned: nextPinned,
        workspaceIdentity: widget.workspaceIdentity,
      );
      if (!mounted) return;
      setState(() => _pinned = nextPinned);
      _showSnack(
        nextPinned
            ? AppLocalizations.of(context).taskPinned
            : AppLocalizations.of(context).taskUnpinned,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack(AppLocalizations.of(context).taskPinFailed);
    }
  }

  Future<void> _renameTask() async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ChatCubit>();
    final controller = TextEditingController(
      text: _displayTitle == l10n.untitledTask ? '' : _displayTitle,
    );
    final nextTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.renameTask),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(hintText: l10n.renameTaskHint),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: Text(l10n.rename),
            ),
          ],
        );
      },
    );
    if (nextTitle == null) return;
    try {
      await _taskService(cubit).renameTask(
        taskId: widget.task.taskId,
        workspacePath: _workspacePath,
        title: nextTitle,
        workspaceIdentity: widget.workspaceIdentity,
      );
      if (!mounted) return;
      setState(() {
        _displayTitle = nextTitle.isEmpty ? l10n.untitledTask : nextTitle;
      });
      _showSnack(l10n.taskRenamed);
    } catch (_) {
      if (!mounted) return;
      _showSnack(l10n.taskRenameFailed);
    }
  }

  Future<void> _archiveTask() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.archiveTaskConfirmTitle),
        content: Text(l10n.archiveTaskConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.archiveTask),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final cubit = context.read<ChatCubit>();
    try {
      await _taskService(cubit).archiveTask(
        taskId: widget.task.taskId,
        workspacePath: _workspacePath,
        workspaceIdentity: widget.workspaceIdentity,
      );
      if (!mounted) return;
      _showSnack(l10n.taskArchived);
      Navigator.of(context).maybePop();
    } catch (_) {
      if (!mounted) return;
      _showSnack(l10n.taskArchiveFailed);
    }
  }

  Future<void> _markTaskUnread() async {
    final cubit = context.read<ChatCubit>();
    try {
      await _taskService(cubit).setTaskUnread(
        taskId: widget.task.taskId,
        workspacePath: _workspacePath,
        unread: true,
        workspaceIdentity: widget.workspaceIdentity,
      );
      if (!mounted) return;
      _showSnack(AppLocalizations.of(context).taskMarkedUnread);
    } catch (_) {
      if (!mounted) return;
      _showSnack(AppLocalizations.of(context).taskMarkUnreadFailed);
    }
  }

  Future<void> _reportIssue() async {
    final l10n = AppLocalizations.of(context);
    final task = widget.task;
    final title = _displayTitle == l10n.untitledTask ? l10n.untitledTask : _displayTitle;
    final description = buildTaskFeedbackDescription(
      l10n: l10n,
      taskTitle: title,
      taskId: task.taskId,
      workspacePath: _workspacePath,
      taskSessionPath: _taskSessionPath,
      taskLogPath: _taskLogPath,
    );
    final cubit = context.read<ChatCubit>();
    try {
      final ticketId = await _taskService(cubit).submitTaskFeedback(
        title: l10n.feedbackTaskTitle(title).length > 80
            ? l10n.feedbackTaskTitle(title).substring(0, 80)
            : l10n.feedbackTaskTitle(title),
        description: description,
      );
      if (!mounted) return;
      if (ticketId != null) {
        _showSnack(l10n.feedbackOpened);
        return;
      }
    } catch (_) {
      // Fall back to clipboard below.
    }
    await Clipboard.setData(ClipboardData(text: description));
    if (!mounted) return;
    _showSnack(l10n.feedbackCopiedToClipboard);
  }

  void _viewModelTrajectory() {
    _showSnack(AppLocalizations.of(context).modelTrajectoryDesktopOnly);
  }

  Future<void> _handleTaskMenuAction(ChatTaskMenuAction action) async {
    final l10n = AppLocalizations.of(context);
    switch (action) {
      case ChatTaskMenuAction.pinTask:
        await _pinTask();
      case ChatTaskMenuAction.renameTask:
        await _renameTask();
      case ChatTaskMenuAction.archiveTask:
        await _archiveTask();
      case ChatTaskMenuAction.markAsUnread:
        await _markTaskUnread();
      case ChatTaskMenuAction.copyPath:
        await _copyLabelledText(l10n.copyPath, _workspacePath);
      case ChatTaskMenuAction.copyTaskPath:
        await _copyLabelledText(l10n.copyTaskPath, _taskSessionPath);
      case ChatTaskMenuAction.copyLogPath:
        await _copyLabelledText(l10n.copyLogPath, _taskLogPath);
      case ChatTaskMenuAction.copySessionId:
        await _copyLabelledText(l10n.copySessionId, widget.task.taskId);
      case ChatTaskMenuAction.viewModelTrajectory:
        _viewModelTrajectory();
      case ChatTaskMenuAction.reportIssue:
        await _reportIssue();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final task = widget.task;
    final taskTitle =
        _displayTitle.isEmpty ? l10n.untitledTask : _displayTitle;
    final canSend =
        _composerController.text.trim().isNotEmpty && !_sending;

    return PopScope<Object?>(
      canPop: !_sidePaneOpen,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !_sidePaneOpen) return;
        setState(() {
          _sidePaneOpen = false;
          _sidePaneInitialTab = null;
        });
      },
      child: Scaffold(
      backgroundColor: colors.backgroundWinAlt,
      body: SafeArea(
        child: Stack(
          children: [
            AbsorbPointer(
              absorbing: _sidePaneOpen,
              child: Column(
              children: [
                _ChatTopBar(
                  title: l10n.taskChatTitle,
                  onBack: () => Navigator.of(context).maybePop(),
                  themeController: context.read<ThemeController>(),
                  localeController: context.read<LocaleController>(),
                ),
                BlocBuilder<ChatCubit, ChatState>(
                  builder: (context, chatState) {
                    return _ChatWorkspaceHeader(
                      taskTitle: taskTitle,
                      contextBar: ComposerContextBar(
                        workspaceLabel: _workspaceLabel,
                        workspacePath: _workspacePath,
                        workspaces: _availableWorkspaces,
                        currentBranch: _currentBranch,
                        branches: _branches,
                        branchesLoading: _branchesLoading,
                        branchesError: _branchesError,
                        enabled:
                            chatState.status == ChatStatus.live && !_sending,
                        onWorkspaceSelected: _selectWorkspace,
                        onOpenBranches: _loadBranches,
                        onBranchSelected: _switchBranch,
                        onCreateBranch: _createBranch,
                        onGitGraph: _openGitGraph,
                      ),
                      taskMenu: ChatTaskMenu(
                        pinned: _pinned,
                        bridgeReady: chatState.status == ChatStatus.live,
                        taskPathLoading: _taskPathsLoading,
                        logPathLoading: _taskPathsLoading,
                        taskPath: _taskSessionPath,
                        logPath: _taskLogPath,
                        onAction: _handleTaskMenuAction,
                      ),
                      onToggleSidePane: () =>
                          setState(() => _sidePaneOpen = !_sidePaneOpen),
                      onToggleSearch: () =>
                          setState(() => _searchOpen = !_searchOpen),
                      onShareConversation: _shareConversation,
                      sidePaneOpen: _sidePaneOpen,
                    );
                  },
                ),
                Expanded(
                  child: BlocConsumer<ChatCubit, ChatState>(
                    listenWhen: (prev, next) =>
                        prev.status != ChatStatus.live &&
                        next.status == ChatStatus.live,
                    listener: (context, state) {
                      if (!_modelsLoaded && !_modelsLoading) {
                        unawaited(_ensureModelsLoaded());
                      }
                      unawaited(_loadBranches());
                      unawaited(_loadTaskPaths());
                    },
                    builder: (context, state) {
                      return Stack(
                        children: [
                          Column(
                            children: [
                              if (_searchOpen)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                                  child: TextField(
                                    autofocus: true,
                                    onChanged: (v) =>
                                        setState(() => _chatQuery = v),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      hintText: AppLocalizations.of(context)
                                          .chatSearchHistory,
                                      prefixIcon: const Icon(
                                          Icons.search_rounded, size: 18),
                                      suffixIcon: IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.close_rounded,
                                            size: 16),
                                        onPressed: () => setState(() {
                                          _searchOpen = false;
                                          _chatQuery = '';
                                        }),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: _Body(
                                  state: state,
                                  task: task,
                                  relay: widget.relay,
                                  workspaces: _availableWorkspaces,
                                  workspaceIdentity: widget.workspaceIdentity,
                                  bookmarks: _bookmarks,
                                  onToggleBookmark: _toggleBookmark,
                                  searchQuery: _chatQuery,
                                  onEditUserMessage: (text) async {
                                    final ok = await context
                                        .read<ChatCubit>()
                                        .editLastUserQuery(text);
                                    if (!ok && mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(AppLocalizations.of(
                                                  context)
                                              .chatEditRequestFailed),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ),
                              if (state.status == ChatStatus.live) ...[
                                TodoStepsCard(steps: state.todoSteps),
                                ActivityStatusCard(
                                  goal: state.goal,
                                  workflowRuns: state.workflowRuns,
                                  backgroundWorks: state.backgroundWorks,
                                  onPauseGoal: state.goal != null &&
                                          !state.goalPaused
                                      ? () => context
                                          .read<ChatCubit>()
                                          .setGoalPaused(true)
                                      : null,
                                  onResumeGoal: state.goal != null &&
                                          state.goalPaused
                                      ? () => context
                                          .read<ChatCubit>()
                                          .setGoalPaused(false)
                                      : null,
                                  onCancelWork: (workId) => context
                                      .read<ChatCubit>()
                                      .cancelBackgroundWork(workId),
                                ),
                                if (state.pendingInteractions.isNotEmpty)
                                  PendingInteractionBanner(
                                    numberedOptions: true,
                                    interaction:
                                        state.pendingInteractions.first,
                                    responding: _respondingToInteraction,
                                    onRespond: (answer) async {
                                      setState(() =>
                                          _respondingToInteraction = true);
                                      try {
                                        return await context
                                            .read<ChatCubit>()
                                            .resolveInteraction(
                                              state.pendingInteractions.first
                                                  .interactionId,
                                              answer,
                                            );
                                      } finally {
                                        if (mounted) {
                                          setState(() =>
                                              _respondingToInteraction = false);
                                        }
                                      }
                                    },
                                    onSnooze: () => context
                                        .read<ChatCubit>()
                                        .snoozeInteractionAutoResolution(
                                          state.pendingInteractions.first
                                              .interactionId,
                                        ),
                                  ),
                                if (_composerError != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 0, 16, 8),
                                    child: Text(
                                      _composerError!,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: colors.destructive,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                MessageQueuePanel(
                                  items: _queuedMessages,
                                  confirming: _queueConfirming,
                                  onRunNow: _runQueuedItem,
                                  onEdit: _editQueuedItem,
                                  onRemove: _removeQueuedItem,
                                  onClearAndSend: () async {
                                    final text = _composerController.text.trim();
                                    setState(() => _queueConfirming = false);
                                    if (text.isEmpty) return;
                                    final bridge = context
                                        .read<ChatCubit>()
                                        .bridgeForAttachments;
                                    if (bridge == null) return;
                                    await ConversationCommandService(
                                      bridge: bridge,
                                      workspacePath: _workspacePath,
                                      workspaceIdentity: widget.workspaceIdentity,
                                      sessionId: widget.task.taskId,
                                    ).sendTextWithQueueAction(
                                      text,
                                      queueAction: 'clearQueueAndSend',
                                      queueItemIds: _queuedMessages
                                          .map((e) => e.queueItemId)
                                          .toList(),
                                    );
                                    if (!mounted) return;
                                    setState(() {
                                      _queuedMessages.clear();
                                      _composerController.clear();
                                    });
                                  },
                                  onKeepAndSend: () async {
                                    final text = _composerController.text.trim();
                                    setState(() => _queueConfirming = false);
                                    if (text.isEmpty) return;
                                    final bridge = context
                                        .read<ChatCubit>()
                                        .bridgeForAttachments;
                                    if (bridge == null) return;
                                    await ConversationCommandService(
                                      bridge: bridge,
                                      workspacePath: _workspacePath,
                                      workspaceIdentity: widget.workspaceIdentity,
                                      sessionId: widget.task.taskId,
                                    ).sendTextWithQueueAction(
                                      text,
                                      queueAction: 'keepQueueAndSend',
                                    );
                                    if (!mounted) return;
                                    setState(() => _composerController.clear());
                                  },
                                  onCancelConfirm: () =>
                                      setState(() => _queueConfirming = false),
                                ),
                                ChatComposer(
                                  controller: _composerController,
                                  focusNode: _composerFocus,
                                  sending: _sending || _stopping,
                                  isTaskRunning: state.isTaskRunning,
                                  onStop: _stopGeneration,
                                  onVoiceResult: (text) {
                                    final current = _composerController.text;
                                    final next = current.trim().isEmpty
                                        ? text
                                        : '$current $text';
                                    _composerController.value = TextEditingValue(
                                      text: next,
                                      selection: TextSelection.collapsed(
                                          offset: next.length),
                                    );
                                    setState(() {});
                                  },
                                  deliveryMode: _deliveryMode,
                                  onToggleDeliveryMode: () => setState(() {
                                    _deliveryMode = _deliveryMode == 'enqueue'
                                        ? 'sendNow'
                                        : 'enqueue';
                                    _queueConfirming = false;
                                  }),
                                  onPickAttachment: _pickAttachment,
                                  attachments: _attachmentNames,
                                  attachmentProgress: _attachmentProgress,
                                  usageSummary: state.usage?.formatSummary(),
                                  onRemoveAttachment: (index) => setState(() {
                                    final removed = _attachmentNames.removeAt(index);
                                    _attachmentRefs.removeAt(index);
                                    _attachmentProgress.remove(removed);
                                  }),
                                  canSend: canSend &&
                                      state.pendingInteractions.isEmpty,
                                  placeholder: l10n.chatPlaceholderFollowUp,
                                  mode: _mode,
                                  thoughtLevel: _thoughtLevel,
                                  model: _model,
                                  providers: _providers,
                                  modelsLoading: _modelsLoading,
                                  modelsError: _modelsError,
                                  onChanged: (_) => setState(() {}),
                                  onSend: _sendFollowUp,
                                  onInsertToken: _insertToken,
                                  onModeChanged: (mode) => setState(() {
                                    _mode = mode;
                                    _composerSettingsDirty = true;
                                  }),
                                  onThoughtLevelChanged: (level) => setState(() {
                                    _thoughtLevel = level;
                                    _composerSettingsDirty = true;
                                  }),
                                  onModelChanged: (model) => setState(() {
                                    _model = model;
                                    _composerSettingsDirty = true;
                                  }),
                                  onOpenModelPicker: _ensureModelsLoaded,
                                ),
                              ],
                            ],
                          ),
                          if (state.status == ChatStatus.live &&
                              state.pendingInteractions.isNotEmpty &&
                              (state.pendingInteractions.first.kind ==
                                      'userInput' ||
                                  state.pendingInteractions.first.kind ==
                                      'elicitation'))
                            Builder(builder: (dialogContext) {
                              PendingInteractionDialog.show(
                                dialogContext,
                              interaction: state.pendingInteractions.first,
                              responding: _respondingToInteraction,
                              onRespond: (answer) async {
                                setState(() =>
                                    _respondingToInteraction = true);
                                try {
                                  return await context
                                      .read<ChatCubit>()
                                      .resolveInteraction(
                                        state.pendingInteractions.first
                                            .interactionId,
                                        answer,
                                      );
                                } finally {
                                  if (mounted) {
                                    setState(() =>
                                        _respondingToInteraction = false);
                                  }
                                }
                              },
                              );
                              return const SizedBox.shrink();
                            }),
                          if (state.status == ChatStatus.live &&
                              !state.isTaskRunning &&
                              (task.status == TaskStatus.completed ||
                                  state.usage != null))
                            Positioned(
                              top: 12,
                              right: 12,
                              left: 12,
                              child: Align(
                                alignment: Alignment.topRight,
                                child: _ChatStatusChip(
                                  label: state.usage?.formatSummary() ?? taskTitle,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
              ),
            ),
            if (_sidePaneOpen)
              BlocBuilder<ChatCubit, ChatState>(
                builder: (context, chatState) {
                  return ChatSidePane(
                    workspacePath: _workspacePath,
                    workspaceLabel: _workspaceLabel,
                    git: _git(context.read<ChatCubit>()),
                    bridge: chatState.status == ChatStatus.live
                        ? context.read<ChatCubit>().bridgeForAttachments
                        : null,
                    sessionUrl: widget.relay.host.isEmpty
                        ? ''
                        : 'https://${widget.relay.host}/remote/v4?sid=${widget.relay.deviceSid}&mid=${widget.relay.deviceMid}&app_version=${widget.relay.appVersion}',
                    bridgeReady: chatState.status == ChatStatus.live,
                    initialTab: _sidePaneInitialTab,
                    onClose: () => setState(() {
                      _sidePaneOpen = false;
                      _sidePaneInitialTab = null;
                    }),
                  );
                },
              ),
          ],
        ),
      ),
      ),
    );
  }
}

String _basename(String path) {
  if (path.isEmpty) return path;
  final normalized = path.replaceAll('\\', '/');
  final i = normalized.lastIndexOf('/');
  return i < 0 ? normalized : normalized.substring(i + 1);
}

class _ChatTopBar extends StatelessWidget {
  const _ChatTopBar({
    required this.title,
    required this.onBack,
    required this.themeController,
    required this.localeController,
  });

  final String title;
  final VoidCallback onBack;
  final ThemeController themeController;
  final LocaleController localeController;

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
          ListenableBuilder(
            listenable: localeController,
            builder: (context, _) => PopupMenuButton<LocalePreference>(
              tooltip: AppLocalizations.of(context).chooseLanguageTooltip,
              padding: EdgeInsets.zero,
              iconSize: 18,
              constraints: const BoxConstraints(minWidth: 180),
              position: PopupMenuPosition.under,
              color: colors.menu,
              onSelected: localeController.setPreference,
              itemBuilder: (context) {
                final l10n = AppLocalizations.of(context);
                final pref = localeController.preference;
                return [
                  for (final entry in [
                    (LocalePreference.system, l10n.languageSystemDefault),
                    (LocalePreference.en, l10n.languageEnglish),
                    (LocalePreference.ru, l10n.languageRussian),
                    (LocalePreference.zh, l10n.languageChinese),
                  ])
                    PopupMenuItem(
                      value: entry.$1,
                      height: 36,
                      child: Row(
                        children: [
                          if (pref == entry.$1)
                            Icon(Icons.check_rounded,
                                size: 14, color: colors.primary)
                          else
                            const SizedBox(width: 14),
                          const SizedBox(width: 8),
                          Text(entry.$2),
                        ],
                      ),
                    ),
                ];
              },
              child: Icon(Icons.language_rounded,
                  size: 16, color: colors.foreground),
            ),
          ),
          const SizedBox(width: 4),
          ListenableBuilder(
            listenable: themeController,
            builder: (context, _) => PopupMenuButton<ThemePreference>(
              tooltip: AppLocalizations.of(context).chooseThemeTooltip,
              padding: EdgeInsets.zero,
              iconSize: 18,
              constraints: const BoxConstraints(minWidth: 180),
              position: PopupMenuPosition.under,
              color: colors.menu,
              onSelected: themeController.setPreference,
              itemBuilder: (context) {
                final l10n = AppLocalizations.of(context);
                final pref = themeController.preference;
                return [
                  for (final entry in [
                    (ThemePreference.system, l10n.themeSystemDefault),
                    (ThemePreference.dark, l10n.themeDark),
                    (ThemePreference.light, l10n.themeLight),
                  ])
                    PopupMenuItem(
                      value: entry.$1,
                      height: 36,
                      child: Row(
                        children: [
                          if (pref == entry.$1)
                            Icon(Icons.check_rounded,
                                size: 14, color: colors.primary)
                          else
                            const SizedBox(width: 14),
                          const SizedBox(width: 8),
                          Text(entry.$2),
                        ],
                      ),
                    ),
                ];
              },
              child: Icon(Icons.brightness_6_outlined,
                  size: 16, color: colors.foreground),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatWorkspaceHeader extends StatelessWidget {
  const _ChatWorkspaceHeader({
    required this.taskTitle,
    required this.contextBar,
    required this.taskMenu,
    required this.onToggleSidePane,
    required this.sidePaneOpen,
    this.onShareConversation,
    this.onToggleSearch,
  });

  final String taskTitle;
  final Widget contextBar;
  final Widget taskMenu;
  final VoidCallback onToggleSidePane;
  final bool sidePaneOpen;
  final VoidCallback? onShareConversation;
  final VoidCallback? onToggleSearch;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    // Compact remote-control layout (web `compactForRemoteControl`): on
    // 320–360 px screens give the title less space so the workspace/branch
    // picker and action buttons never overflow.
    final compact = isCompactChatHeader(screenWidth);
    final titleMaxWidth = screenWidth * (compact ? 0.18 : 0.32);

    return Container(
      height: 44,
      padding: EdgeInsets.fromLTRB(compact ? 10 : 16, 0, compact ? 4 : 8, 0),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: titleMaxWidth),
                    child: Text(
                      taskTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                        color: colors.foreground,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  flex: compact ? 3 : 2,
                  child: contextBar,
                ),
                if (compact)
                  SizedBox(
                    width: 28,
                    child: FittedBox(child: taskMenu),
                  )
                else
                  taskMenu,
              ],
            ),
          ),
          const SizedBox(width: 4),
          if (onToggleSearch != null)
            _HeaderGhostIconButton(
              tooltip: AppLocalizations.of(context).chatSearchHistory,
              onPressed: onToggleSearch,
              child: Icon(Icons.search_rounded,
                  size: 16, color: colors.foreground),
            ),
          const SizedBox(width: 4),
          if (onShareConversation != null)
            _HeaderGhostIconButton(
              tooltip: l10n.chatShareTooltip,
              onPressed: onShareConversation,
              child: Icon(Icons.ios_share_rounded,
                  size: 16, color: colors.foreground),
            ),
          const SizedBox(width: 4),
          _HeaderGhostIconButton(
            tooltip: sidePaneOpen
                ? l10n.collapseSidePane
                : l10n.expandSidePane,
            onPressed: onToggleSidePane,
            backgroundColor: sidePaneOpen ? colors.hover : null,
            child: LucideIcon(
              sidePaneOpen
                  ? LucideIconKind.panelRightClose
                  : LucideIconKind.panelRightOpen,
              size: 16,
              color: colors.foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Square ghost icon button (`size-7 rounded-lg`).
class _HeaderGhostIconButton extends StatelessWidget {
  const _HeaderGhostIconButton({
    required this.tooltip,
    this.onPressed,
    this.backgroundColor,
    required this.child,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = SizedBox(
      width: 28,
      height: 28,
      child: Center(child: child),
    );

    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor ?? Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: onPressed != null
            ? InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onPressed,
                child: content,
              )
            : content,
      ),
    );
  }
}

class _ChatStatusChip extends StatelessWidget {
  const _ChatStatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    return Material(
      color: colors.card,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline_rounded,
                size: 16, color: colors.success),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: colors.foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.task,
    required this.relay,
    required this.workspaces,
    this.workspaceIdentity,
    this.onEditUserMessage,
    this.bookmarks = const {},
    this.onToggleBookmark,
    this.searchQuery = '',
  });

  final ChatState state;
  final RemoteTask task;
  final RelayClient relay;
  final List<RemoteWorkspace> workspaces;
  final String? workspaceIdentity;
  final Future<void> Function(String text)? onEditUserMessage;
  final Set<String> bookmarks;
  final Future<void> Function(String messageId)? onToggleBookmark;
  final String searchQuery;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ZaiColors.of(context);
    switch (state.status) {
      case ChatStatus.connecting:
      case ChatStatus.waitingBridge:
        return _Centered(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: colors.primary),
              const SizedBox(height: 12),
              Text(l10n.connectingToSession,
                  style: TextStyle(color: colors.foregroundSubtle)),
            ],
          ),
        );
      case ChatStatus.error:
        return _Centered(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline_rounded,
                    size: 36, color: colors.destructive),
                const SizedBox(height: 12),
                Text(
                  state.error ?? l10n.chatLoadError,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.foreground),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.read<ChatCubit>().start(),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(l10n.retry),
                ),
              ],
            ),
          ),
        );
      case ChatStatus.live:
        if (state.messages.isEmpty) {
          return _Centered(
            child: Text(l10n.noMessagesYet,
                style: TextStyle(color: colors.foregroundSubtle)),
          );
        }
        return _MessageList(
          messages: state.messages,
          isRunning: state.isTaskRunning,
          relay: relay,
          task: task,
          workspaces: workspaces,
          workspaceIdentity: workspaceIdentity,
          onEditUserMessage: onEditUserMessage,
          bookmarks: bookmarks,
          onToggleBookmark: onToggleBookmark,
          searchQuery: searchQuery,
          hasMoreHistory: state.hasMoreHistory,
          isLoadingEarlier: state.isLoadingEarlier,
        );
    }
  }
}

/// One user prompt plus the assistant reply chain that follows it.
class _ChatTurn {
  const _ChatTurn({this.user, this.assistants = const []});

  final ChatMessage? user;
  final List<ChatMessage> assistants;
}

List<_ChatTurn> _groupTurns(List<ChatMessage> messages) {
  final turns = <_ChatTurn>[];
  ChatMessage? user;
  final assistants = <ChatMessage>[];

  void flush() {
    if (user != null || assistants.isNotEmpty) {
      turns.add(_ChatTurn(user: user, assistants: List.unmodifiable(assistants)));
      user = null;
      assistants.clear();
    }
  }

  for (final message in messages) {
    if (message.role == ChatRole.user) {
      flush();
      user = message;
    } else if (message.role == ChatRole.assistant) {
      assistants.add(message);
    } else if (!message.isEmpty) {
      assistants.add(message);
    }
  }
  flush();
  return turns;
}

/// Splits assistant parts into hidden history vs the final visible reply.
({List<ChatPart> history, String? latestText}) _splitAssistantContent(
  List<ChatMessage> assistants,
) {
  final allParts = <ChatPart>[
    for (final m in assistants) ...m.parts,
  ];
  if (allParts.isEmpty) return (history: const [], latestText: null);

  var lastTextIndex = -1;
  for (var i = allParts.length - 1; i >= 0; i--) {
    if (allParts[i] is TextPart) {
      lastTextIndex = i;
      break;
    }
  }
  if (lastTextIndex < 0) {
    return (history: allParts, latestText: null);
  }
  final latest = (allParts[lastTextIndex] as TextPart).text;
  if (lastTextIndex == 0) {
    return (history: const [], latestText: latest);
  }
  return (
    history: allParts.sublist(0, lastTextIndex),
    latestText: latest,
  );
}

Duration? _assistantWorkDuration(List<ChatMessage> assistants) {
  if (assistants.isEmpty) return null;
  final start = assistants.first.createdAt;
  final end = assistants.last.completedAt ?? assistants.last.createdAt;
  if (start == null || end == null) return null;
  final d = end.difference(start);
  return d.isNegative ? null : d;
}

class _MessageList extends StatefulWidget {
  const _MessageList({
    required this.messages,
    required this.isRunning,
    required this.relay,
    required this.task,
    required this.workspaces,
    this.workspaceIdentity,
    this.onEditUserMessage,
    this.bookmarks = const {},
    this.onToggleBookmark,
    this.searchQuery = '',
    this.hasMoreHistory = true,
    this.isLoadingEarlier = false,
  });

  final List<ChatMessage> messages;
  final bool isRunning;
  final RelayClient relay;
  final RemoteTask task;
  final List<RemoteWorkspace> workspaces;
  final String? workspaceIdentity;
  final Future<void> Function(String text)? onEditUserMessage;
  final Set<String> bookmarks;
  final Future<void> Function(String messageId)? onToggleBookmark;
  final String searchQuery;
  final bool hasMoreHistory;
  final bool isLoadingEarlier;

  @override
  State<_MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<_MessageList> {
  final _controller = ScrollController();
  int? _forkingTurnIndex;
  DateTime? _runStartedAt;

  /// Whether the view is pinned to the bottom. While true, new content keeps
  /// the latest message in view; once the user scrolls up to read history we
  /// stop auto-scrolling and offer a jump-to-bottom button instead.
  bool _stuckToBottom = true;

  /// Distance from the bottom (px) still considered "at the bottom".
  static const _bottomThreshold = 120.0;

  Future<void> _forkTurn(int turnIndex, String messageId) async {
    if (_forkingTurnIndex != null) return;
    setState(() => _forkingTurnIndex = turnIndex);
    final l10n = AppLocalizations.of(context);
    try {
      final cubit = context.read<ChatCubit>();
      final forked = await cubit.forkAfterTurn(
        turnIndex: turnIndex,
        messageId: messageId,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            relay: widget.relay,
            task: forked,
            workspaceIdentity: widget.workspaceIdentity,
            workspaces: widget.workspaces,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.forkMessageFailed)),
      );
    } finally {
      if (mounted) setState(() => _forkingTurnIndex = null);
    }
  }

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
    if (widget.isRunning && !old.isRunning) {
      _runStartedAt = DateTime.now();
    } else if (!widget.isRunning) {
      _runStartedAt = null;
    }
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
    final colors = ZaiColors.of(context);
    final query = widget.searchQuery.trim().toLowerCase();
    final messages = query.isEmpty
        ? widget.messages
        : widget.messages
            .where((m) => m.parts.any((p) =>
                (p is TextPart && p.text.toLowerCase().contains(query)) ||
                (p is ReasoningPart && p.text.toLowerCase().contains(query)) ||
                (p is ToolPart &&
                    (p.toolName.toLowerCase().contains(query) ||
                        (p.output ?? '').toLowerCase().contains(query)))))
            .toList();
    final turns = _groupTurns(messages);
    final maxWidth = MediaQuery.sizeOf(context).width.clamp(0, 768).toDouble();

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () async => context.read<ChatCubit>().refresh(),
          color: colors.primary,
          child: ListView.builder(
            controller: _controller,
            padding: const EdgeInsets.fromLTRB(8, 40, 8, 16),
            itemCount: turns.length + (widget.isRunning ? 1 : 0) + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: TextButton(
                      onPressed: widget.hasMoreHistory &&
                              !widget.isLoadingEarlier
                          ? () => context.read<ChatCubit>().loadEarlierMessages()
                          : null,
                      child: Text(
                        widget.isLoadingEarlier
                            ? '…'
                            : l10n.loadEarlierMessages,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.foregroundSubtle,
                        ),
                      ),
                    ),
                  ),
                );
              }
              final turnIndex = index - 1;
              if (turnIndex >= turns.length) {
                return _RunningIndicator(startedAt: _runStartedAt);
              }
              final isLastTurn = turnIndex == turns.length - 1;
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: _ChatTurnView(
                      turn: turns[turnIndex],
                      turnIndex: turnIndex,
                      showActions: !(isLastTurn && widget.isRunning),
                      forking: _forkingTurnIndex == turnIndex,
                      onFeedback: (feedback) => context
                          .read<ChatCubit>()
                          .setAssistantFeedback(
                            turnIndex: turnIndex,
                            feedback: feedback,
                          ),
                      onFork: (messageId) => _forkTurn(turnIndex, messageId),
                      onEditUser: isLastTurn && turns[turnIndex].user != null
                          ? widget.onEditUserMessage
                          : null,
                      bookmarks: widget.bookmarks,
                      onToggleBookmark: widget.onToggleBookmark,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (!_stuckToBottom)
          Positioned(
            right: 16,
            bottom: 16,
            child: Material(
              color: colors.card,
              elevation: 2,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: l10n.scrollToBottom,
                onPressed: () {
                  setState(() => _stuckToBottom = true);
                  _jumpToBottom(animated: true);
                },
                icon: Icon(Icons.arrow_downward_rounded,
                    size: 18, color: colors.foreground),
              ),
            ),
          ),
      ],
    );
  }
}

class _ChatTurnView extends StatelessWidget {
  const _ChatTurnView({
    required this.turn,
    required this.turnIndex,
    required this.showActions,
    required this.forking,
    required this.onFeedback,
    required this.onFork,
    this.onEditUser,
    this.bookmarks = const {},
    this.onToggleBookmark,
  });

  final _ChatTurn turn;
  final int turnIndex;
  final bool showActions;
  final bool forking;
  final Future<void> Function(String? feedback) onFeedback;
  final Future<void> Function(String messageId) onFork;
  final Future<void> Function(String text)? onEditUser;
  final Set<String> bookmarks;
  final Future<void> Function(String messageId)? onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (turn.user != null)
          _UserMessageTile(message: turn.user!, onEdit: onEditUser),
        if (turn.user != null && turn.assistants.isNotEmpty)
          const SizedBox(height: 20),
        if (turn.assistants.isNotEmpty)
          _AssistantTurnTile(
            assistants: turn.assistants,
            showActions: showActions,
            forking: forking,
            onFeedback: onFeedback,
            onFork: onFork,
            bookmarked: turn.assistants.isNotEmpty &&
                bookmarks.contains(turn.assistants.last.messageId),
            onToggleBookmark: turn.assistants.isNotEmpty && onToggleBookmark != null
                ? () => onToggleBookmark!(turn.assistants.last.messageId)
                : null,
          ),
      ],
    );
  }
}

class _UserMessageTile extends StatelessWidget {
  const _UserMessageTile({required this.message, this.onEdit});

  final ChatMessage message;
  final Future<void> Function(String text)? onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final text = message.parts
        .whereType<TextPart>()
        .map((p) => p.text)
        .join('\n')
        .trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.85,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(2),
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
                border: Border.all(color: colors.border),
              ),
              child: SelectableText(
                text,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.75,
                  color: colors.foreground,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ChatUserMessageFooter(
          timestamp: formatMessageTimestamp(l10n, message.createdAt),
          onEdit: onEdit == null || text.isEmpty
              ? null
              : () async {
                    final edited = await showDialog<String>(
                      context: context,
                      builder: (dialogContext) => _EditRequestDialog(
                        initialText: text,
                      ),
                    );
                    if (edited != null && edited.trim().isNotEmpty) {
                      await onEdit!(edited.trim());
                    }
                  },
          onCopy: text.isEmpty
              ? null
              : () => Clipboard.setData(ClipboardData(text: text)),
        ),
      ],
    );
  }
}

class _AssistantTurnTile extends StatefulWidget {
  const _AssistantTurnTile({
    required this.assistants,
    required this.showActions,
    required this.forking,
    required this.onFeedback,
    required this.onFork,
    this.bookmarked = false,
    this.onToggleBookmark,
  });

  final List<ChatMessage> assistants;
  final bool showActions;
  final bool forking;
  final Future<void> Function(String? feedback) onFeedback;
  final Future<void> Function(String messageId) onFork;
  final bool bookmarked;
  final VoidCallback? onToggleBookmark;

  @override
  State<_AssistantTurnTile> createState() => _AssistantTurnTileState();
}

class _AssistantTurnTileState extends State<_AssistantTurnTile> {
  bool _historyOpen = false;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final split = _splitAssistantContent(widget.assistants);
    final duration = _assistantWorkDuration(widget.assistants);
    final changed = [
      for (final m in widget.assistants) ...m.changedFiles,
    ];
    // Deduplicate changed files across assistant messages in the turn.
    final mergedChanged = _mergeChangedFiles(changed);
    final lastAssistant = widget.assistants.last;
    final latestText = split.latestText ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (split.history.isNotEmpty) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.border.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: InkWell(
              onTap: () => setState(() => _historyOpen = !_historyOpen),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      duration != null
                          ? l10n.workedFor(
                              formatWorkDuration(l10n, duration),
                            )
                          : l10n.agentWorking,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.foregroundSubtle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _historyOpen
                          ? Icons.expand_more_rounded
                          : Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.foregroundSubtlest,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_historyOpen)
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final part in split.history)
                    _HistoryPartView(part: part),
                ],
              ),
            ),
        ],
        if (latestText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: MarkdownText(
              latestText,
              baseStyle: TextStyle(
                fontSize: context.watch<DisplayPreferences>().chatFont(13),
                height: 1.75,
              ),
              color: colors.foreground,
            ),
          ),
        if (mergedChanged.isNotEmpty) ...[
          const SizedBox(height: 16),
          _ChangedFilesSummary(files: mergedChanged),
        ],
        if (widget.showActions) ...[
          const SizedBox(height: 8),
          ChatMessageActionBar(
            timestamp: formatMessageTimestamp(
              l10n,
              lastAssistant.completedAt ?? lastAssistant.createdAt,
            ),
            copyText: latestText,
            feedback: lastAssistant.feedback,
            onFeedback: widget.onFeedback,
            onFork: () => widget.onFork(lastAssistant.messageId),
            forking: widget.forking,
            showReactions: context.watch<WebUiPreferences>().reactionsEnabled,
            bookmarked: widget.bookmarked,
            onToggleBookmark: widget.onToggleBookmark,
            onShare: latestText.isEmpty
                ? null
                : () => SharePlus.instance.share(
                    ShareParams(text: latestText)),
          ),
        ],
      ],
    );
  }
}

List<ChangedFile> _mergeChangedFiles(List<ChangedFile> files) {
  final byPath = <String, ChangedFile>{};
  final order = <String>[];
  for (final file in files) {
    final existing = byPath[file.path];
    if (existing == null) {
      order.add(file.path);
      byPath[file.path] = ChangedFile(path: file.path, diffs: [...file.diffs]);
    } else {
      existing.diffs.addAll(file.diffs);
    }
  }
  return [for (final path in order) byPath[path]!];
}

class _HistoryPartView extends StatelessWidget {
  const _HistoryPartView({required this.part});

  final ChatPart part;

  @override
  Widget build(BuildContext context) {
    return switch (part) {
      TextPart(:final text) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: MarkdownText(
            text,
            baseStyle: TextStyle(
              fontSize: context.watch<DisplayPreferences>().chatFont(13),
              height: 1.75,
            ),
            color: ZaiColors.of(context).foreground,
          ),
        ),
      ReasoningPart(:final text) => _ReasoningSummary(text: text),
      ToolPart() => _ToolSummaryLine(tool: part as ToolPart),
    };
  }
}

class _ReasoningSummary extends StatefulWidget {
  const _ReasoningSummary({required this.text});

  final String text;

  @override
  State<_ReasoningSummary> createState() => _ReasoningSummaryState();
}

class _ReasoningSummaryState extends State<_ReasoningSummary> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.psychology_outlined,
                    size: 16, color: colors.foregroundSubtlest),
                const SizedBox(width: 8),
                Text(
                  l10n.thoughtLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.foregroundSubtlest,
                  ),
                ),
                Text(
                  ' ${l10n.thoughtFor(l10n.durationFewSeconds)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.foregroundSubtlest,
                  ),
                ),
                Icon(
                  _open
                      ? Icons.expand_more_rounded
                      : Icons.chevron_right_rounded,
                  size: 16,
                  color: colors.foregroundSubtlest,
                ),
              ],
            ),
          ),
          if (_open) ...[
            const SizedBox(height: 8),
            SelectableText(
              widget.text,
              style: TextStyle(
                fontSize: 13,
                height: 1.6,
                color: colors.foregroundSubtle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToolSummaryLine extends StatefulWidget {
  const _ToolSummaryLine({required this.tool});

  final ToolPart tool;

  @override
  State<_ToolSummaryLine> createState() => _ToolSummaryLineState();
}

class _ToolSummaryLineState extends State<_ToolSummaryLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final tool = widget.tool;
    final diff = tool.diff;
    final label = _toolSummaryLabel(l10n, tool.toolName);
    final detail = _toolSummaryDetail(tool);
    final hasBody = (diff != null && !diff.isEmpty) ||
        (tool.output != null && tool.output!.isNotEmpty);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: hasBody ? () => setState(() => _open = !_open) : null,
            borderRadius: BorderRadius.circular(6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _toolIcon(tool.toolName),
                  size: 16,
                  color: colors.foregroundSubtle,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.foregroundSubtlest,
                  ),
                ),
                if (detail != null) ...[
                  Text(' · ',
                      style: TextStyle(
                          fontSize: 13, color: colors.foregroundSubtlest)),
                  Flexible(
                    child: Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.foregroundSubtlest,
                      ),
                    ),
                  ),
                ],
                if (hasBody)
                  Icon(
                    _open
                        ? Icons.expand_more_rounded
                        : Icons.chevron_right_rounded,
                    size: 16,
                    color: colors.foregroundSubtlest,
                  ),
              ],
            ),
          ),
          if (_open && diff != null && !diff.isEmpty) ...[
            const SizedBox(height: 8),
            ToolDiffView(diff: diff),
          ] else if (_open &&
              tool.output != null &&
              tool.output!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(6),
              ),
              child: VirtualizedToolOutput(text: tool.output!),
            ),
          ],
        ],
      ),
    );
  }
}

String _toolSummaryLabel(AppLocalizations l10n, String toolName) {
  final lower = toolName.toLowerCase();
  if (lower.contains('edit') || lower.contains('write')) {
    return l10n.toolEdited;
  }
  return l10n.toolExplore;
}

String? _toolSummaryDetail(ToolPart tool) {
  final diff = tool.diff;
  if (diff?.filePath != null) {
    final path = diff!.filePath!;
    return path.split('/').last.split('\\').last;
  }
  if (tool.inputSummary != null) return tool.inputSummary;
  return null;
}

IconData _toolIcon(String toolName) {
  final lower = toolName.toLowerCase();
  if (lower.contains('edit') || lower.contains('write')) {
    return Icons.edit_outlined;
  }
  if (lower.contains('bash') || lower.contains('shell')) {
    return Icons.terminal_outlined;
  }
  return Icons.search_rounded;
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
  bool _open = false;
  final _expandedFiles = <String>{};

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final files = widget.files;
    final totalAdded = files.fold(0, (s, f) => s + f.added);
    final totalRemoved = files.fold(0, (s, f) => s + f.removed);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.card,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    _open
                        ? Icons.expand_more_rounded
                        : Icons.chevron_right_rounded,
                    size: 16,
                    color: colors.foregroundSubtlest,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      l10n.changedFilesCount(files.length),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: colors.foreground,
                      ),
                    ),
                  ),
                  if (totalAdded > 0)
                    Text('+$totalAdded',
                        style: TextStyle(
                          fontSize: 13,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600,
                          color: diffAddedForeground(context),
                        )),
                  if (totalAdded > 0 && totalRemoved > 0)
                    const SizedBox(width: 6),
                  if (totalRemoved > 0)
                    Text('−$totalRemoved',
                        style: TextStyle(
                          fontSize: 13,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600,
                          color: diffRemovedForeground(context),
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
                        color: diffAddedForeground(context),
                      )),
                if (file.added > 0 && file.removed > 0)
                  const SizedBox(width: 4),
                if (file.removed > 0)
                  Text('−${file.removed}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: diffRemovedForeground(context),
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
                    child: ToolDiffView(diff: diff),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RunningIndicator extends StatefulWidget {
  const _RunningIndicator({this.startedAt});

  final DateTime? startedAt;

  @override
  State<_RunningIndicator> createState() => _RunningIndicatorState();
}

class _RunningIndicatorState extends State<_RunningIndicator> {
  Timer? _timer;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    if (widget.startedAt != null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _tick++);
      });
    }
  }

  @override
  void didUpdateWidget(covariant _RunningIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startedAt == null && _timer != null) {
      _timer?.cancel();
      _timer = null;
    } else if (widget.startedAt != null && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _tick++);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final started = widget.startedAt;
    // _tick forces a rebuild every second so the duration stays fresh.
    final duration = started == null ? null : DateTime.now().difference(started);
    final label = duration == null
        ? l10n.agentWorking
        : l10n.chatWorkingFor(formatWorkDuration(l10n, duration));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(fontSize: 13, color: colors.foregroundSubtle),
          ),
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

class _EditRequestDialog extends StatefulWidget {
  const _EditRequestDialog({required this.initialText});

  final String initialText;

  @override
  State<_EditRequestDialog> createState() => _EditRequestDialogState();
}

class _EditRequestDialogState extends State<_EditRequestDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.chatEditLastRequest),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 6,
        style: TextStyle(fontSize: 14, color: colors.foreground),
        decoration: InputDecoration(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
