import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'ipc_codec.dart';
import 'conversation_commands.dart';
import '../widgets/activity_status_card.dart';
import '../widgets/todo_steps_card.dart';
import 'git_service.dart';
import 'message_store.dart';
import 'model_provider_catalog.dart';
import 'models/chat_message.dart';
import 'models/remote_task.dart';
import 'models/task_usage.dart';
import 'relay_backoff.dart';
import 'relay_client.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';
import 'session_service.dart';
import 'task_factory.dart';
import 'task_service.dart';

enum ChatStatus { connecting, waitingBridge, live, error }

class ChatState extends Equatable {
  const ChatState({
    this.status = ChatStatus.connecting,
    this.messages = const [],
    this.isTaskRunning = false,
    this.pendingInteractions = const [],
    this.hasMoreHistory = true,
    this.isLoadingEarlier = false,
    this.goal,
    this.workflowRuns = const [],
    this.backgroundWorks = const [],
    this.goalPaused = false,
    this.todoSteps = const [],
    this.usage,
    this.error,
  });

  final ChatStatus status;
  final List<ChatMessage> messages;
  final bool isTaskRunning;
  final List<PendingInteraction> pendingInteractions;
  final bool hasMoreHistory;
  final bool isLoadingEarlier;
  final String? goal;
  final List<WorkflowRunInfo> workflowRuns;
  final List<BackgroundWorkInfo> backgroundWorks;
  final bool goalPaused;
  final List<TodoStep> todoSteps;
  final TaskUsage? usage;
  final String? error;

  ChatState copyWith({
    ChatStatus? status,
    List<ChatMessage>? messages,
    bool? isTaskRunning,
    List<PendingInteraction>? pendingInteractions,
    bool? hasMoreHistory,
    bool? isLoadingEarlier,
    String? goal,
    List<WorkflowRunInfo>? workflowRuns,
    List<BackgroundWorkInfo>? backgroundWorks,
    bool? goalPaused,
    List<TodoStep>? todoSteps,
    TaskUsage? usage,
    Object? error = _sentinel,
  }) {
    return ChatState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      isTaskRunning: isTaskRunning ?? this.isTaskRunning,
      pendingInteractions:
          pendingInteractions ?? this.pendingInteractions,
      hasMoreHistory: hasMoreHistory ?? this.hasMoreHistory,
      isLoadingEarlier: isLoadingEarlier ?? this.isLoadingEarlier,
      goal: goal ?? this.goal,
      workflowRuns: workflowRuns ?? this.workflowRuns,
      backgroundWorks: backgroundWorks ?? this.backgroundWorks,
      goalPaused: goalPaused ?? this.goalPaused,
      todoSteps: todoSteps ?? this.todoSteps,
      usage: usage ?? this.usage,
      error: error == _sentinel ? this.error : error as String?,
    );
  }

  @override
  List<Object?> get props => [
        status,
        messages,
        isTaskRunning,
        pendingInteractions,
        hasMoreHistory,
        isLoadingEarlier,
        goal,
        workflowRuns,
        backgroundWorks,
        goalPaused,
        todoSteps,
        usage,
        error,
      ];
}

const Object _sentinel = Object();

/// Drives a single task's chat: opens an RPC bridge, subscribes to the session
/// event stream, and renders messages **incrementally**.
///
/// Rendering strategy:
///  * The initial `snapshot` event seeds a [MessageStore].
///  * Each `session.event` delta mutates the store in place (append text /
///    reasoning, upsert tool state) — no full re-fetch per event.
///  * A periodic snapshot reconcile (every [_reconcileInterval]) re-requests a
///    fresh snapshot to self-heal any drift from the reconstructed delta rules.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit({
    required RelayClient relay,
    required this.task,
    this.workspaceIdentity,
  }) : _relay = relay, // ignore: prefer_initializing_formals
        super(const ChatState());

  final RelayClient _relay;
  final RemoteTask task;
  final String? workspaceIdentity;

  static const _reconcileInterval = Duration(seconds: 20);
  static const _bridgeInitTimeout = Duration(seconds: 25);
  static const _snapshotFallbackDelay = Duration(seconds: 6);

  /// RPC timeout for the chat-open path (resume/snapshot): a silent relay
  /// must surface an error instead of hanging the screen forever.
  static const _rpcTimeout = Duration(seconds: 30);

  /// Interactive calls (git/task ops, composer) get a longer budget because
  /// legitimate desktop work (e.g. git) can exceed [_rpcTimeout].
  static const _interactiveCallTimeout = Duration(seconds: 60);

  final MessageStore _store = MessageStore();
  List<PendingInteraction> _pendingInteractions = const [];
  RpcBridge? _bridge;
  StreamSubscription<void>? _initSub;
  Timer? _emitDebounce;
  Timer? _reconcileTimer;
  Timer? _bridgeInitTimer;
  Timer? _snapshotFallbackTimer;
  int? _listenerId;
  bool _running = false;
  bool _subscribed = false;
  bool _sessionActivated = false;
  bool _reconciling = false;
  int _rebuildAttempt = 0;
  Timer? _rebuildTimer;
  StreamSubscription<void>? _rebuildSub;

  void start() {
    emit(state.copyWith(status: ChatStatus.connecting, error: null));
    unawaited(_boot());
  }

  /// Rebuilds a degraded bridge using the web retry ladder `[1s, 2s, 5s]`
  /// (`RelayBackoff.bridgeRebuildDelay`), reusing `recoveryId` on the relay.
  void _rebuildBridge(String reason) {
    if (isClosed) return;
    final delayMs = RelayBackoff.bridgeRebuildDelay(_rebuildAttempt);
    if (delayMs == null) {
      emit(state.copyWith(
        status: ChatStatus.error,
        error: 'Bridge degraded ($reason) after $_rebuildAttempt retries',
      ));
      return;
    }
    _rebuildAttempt += 1;
    emit(state.copyWith(status: ChatStatus.waitingBridge, error: null));
    _rebuildTimer?.cancel();
    _rebuildSub?.cancel();
    _rebuildTimer = Timer(Duration(milliseconds: delayMs), () {
      _rebuildTimer = null;
      if (isClosed) return;
      _teardown();
      final bridge = _relay.openBridge(
        task.workspacePath,
        taskId: task.taskId,
      );
      _bridge = bridge;
      _rebuildSub = bridge.onBridgeError.listen((nextReason) {
        if (isClosed) return;
        _rebuildBridge(nextReason);
      });
      bridge.channelReady.timeout(_bridgeInitTimeout).then((_) {
        if (isClosed) return;
        _rebuildAttempt = 0;
        _rebuildSub?.cancel();
        _rebuildSub = null;
        _initSub = bridge.onBridgeError.listen((nextReason) {
          if (isClosed) return;
          _rebuildBridge(nextReason);
        });
        _subscribe();
        emit(state.copyWith(status: ChatStatus.live, error: null));
      }).catchError((Object _) {
        if (isClosed) return;
        _rebuildBridge('bridge init timeout');
      });
    });
  }

  Future<void> _boot() async {
    final bridge = _relay.openBridge(task.workspacePath, taskId: task.taskId);
    _bridge = bridge;
    _running = task.isRunning;
    emit(state.copyWith(status: ChatStatus.waitingBridge));

    _initSub = bridge.onBridgeError.listen(_rebuildBridge);

    try {
      await bridge.channelReady.timeout(_bridgeInitTimeout);
      if (isClosed) return;

      await _ensureSessionActive(bridge);
      if (isClosed) return;

      _subscribe();

      _bridgeInitTimer = Timer(_bridgeInitTimeout, () {
        if (isClosed || state.status == ChatStatus.live) return;
        unawaited(_loadSnapshotViaReadSession(
          errorIfEmpty: 'Timed out waiting for workspace bridge',
        ));
      });

      _snapshotFallbackTimer = Timer(_snapshotFallbackDelay, () {
        if (isClosed || state.status == ChatStatus.live) return;
        unawaited(_loadSnapshotViaReadSession());
      });
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(status: ChatStatus.error, error: _describeError(e)));
    }
  }

  Map<String, dynamic> _sessionScope() => {
        'workspacePath': task.workspacePath,
        if (workspaceIdentity != null && workspaceIdentity!.trim().isNotEmpty)
          'workspaceIdentity': workspaceIdentity!.trim(),
        'sessionId': task.taskId,
      };

  /// Desktop sessions are inactive until `resumeSession` (web `useTaskRestore`).
  ///
  /// A timeout here does not fail the chat open: resume only gates sending,
  /// and the next send retries it. Other errors (degraded bridge) propagate.
  Future<void> _ensureSessionActive(RpcBridge bridge) async {
    if (_sessionActivated) return;
    try {
      await _resumeSessionForSend(bridge);
      _sessionActivated = true;
    } on TimeoutException {
      // Keep opening the chat; snapshot fallbacks decide liveness.
    }
  }

  Future<void> _resumeSessionForSend(RpcBridge bridge) async {
    try {
      await bridge.call(
        RpcChannels.session,
        'resumeSession',
        _sessionScope(),
      ).timeout(_rpcTimeout);
    } catch (e) {
      if (!isSessionInactiveIpcError(e)) rethrow;
    }
  }

  void _subscribe() {
    if (_subscribed) return;
    final bridge = _bridge;
    if (bridge == null) return;
    _subscribed = true;

    final arg = SessionSubscription(
      workspacePath: task.workspacePath,
      sessionId: task.taskId,
      workspaceIdentity: workspaceIdentity,
      includeSnapshot: true,
    ).toArg();
    _listenerId = bridge.listen(
      RpcChannels.session,
      RpcEvents.dynamicSessionEvent,
      _onSessionEvent,
      arg,
    );
    _startReconcile();
  }

  void _onSessionEvent(Object? data) {
    final map = asStringKeyedMap(data);
    if (map == null) return;

    switch (map['type']) {
      case SessionEventType.snapshot:
        _store.applySnapshot(map['snapshot']);
        _applyPendingInteractionsFromSnapshot(map['snapshot']);
        _applyActivityFromSnapshot(map['snapshot']);
        _emitNow();
      case SessionEventType.stateUpdated:
        _applyPendingInteractionsFromSnapshot(map);
        _emitNow();
      case SessionEventType.permissionRequest:
      case SessionEventType.userInputRequest:
        final interaction = PendingInteraction.fromJson(map);
        if (interaction != null) {
          _setPendingInteractions([interaction]);
        }
      case SessionEventType.sessionEvent:
        final event = asStringKeyedMap(map['event']);
        if (event == null) return;
        _trackRunning(event['type']);
        final mutated = _store.applySessionEvent(event);
        final pending = asStringKeyedMap(event['pendingInteractions']);
        if (pending != null || event.containsKey('pendingInteractions')) {
          _applyPendingInteractionsFromSnapshot(event);
        } else if (event['type'] == 'permission_resolved' ||
            event['type'] == 'elicitation_resolved') {
          _setPendingInteractions(const []);
        }
        if (mutated) _emitDebounced();
    }
  }

  void _applyPendingInteractionsFromSnapshot(Object? raw) {
    final map = asStringKeyedMap(raw);
    if (map == null) return;
    final snapshot = asStringKeyedMap(map['snapshot']) ?? map;
    if (!snapshot.containsKey('pendingInteractions')) return;
    _setPendingInteractions(
      PendingInteraction.fromList(snapshot['pendingInteractions']),
    );
  }

  void _applyActivityFromSnapshot(Object? raw) {
    final map = asStringKeyedMap(raw);
    if (map == null) return;
    final snapshot = asStringKeyedMap(map['snapshot']) ?? map;
    final goalRaw = snapshot['goal'];
    String? goal;
    if (goalRaw is String && goalRaw.trim().isNotEmpty) {
      goal = goalRaw.trim();
    } else {
      final goalMap = asStringKeyedMap(goalRaw);
      goal = goalMap?['objective']?.toString() ??
          goalMap?['text']?.toString();
    }
    final runs = WorkflowRunInfo.fromJson(snapshot['workflowRuns']);
    final works = BackgroundWorkInfo.fromJson(snapshot['backgroundWorks']);
    final paused = asStringKeyedMap(snapshot['goal']) == null
        ? false
        : (asStringKeyedMap(snapshot['goal'])!['status'] == 'paused');
    if (isClosed) return;
    emit(state.copyWith(
      goal: goal,
      workflowRuns: runs,
      backgroundWorks: works,
      goalPaused: paused,
      todoSteps: TodoStep.fromJson(snapshot['todos'] ?? snapshot['todoSteps']),
      usage: TaskUsage.fromSnapshot(snapshot),
    ));
  }

  /// Pauses or resumes the active goal (web `pauseGoal` / `resumeGoal`).
  Future<bool> setGoalPaused(bool paused) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) return false;
    final service = ConversationCommandService(
      bridge: bridge,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      sessionId: task.taskId,
    );
    final result = await (paused ? service.pauseGoal() : service.resumeGoal())
        .timeout(_interactiveCallTimeout);
    final accepted = ConversationCommandService.isAccepted(result);
    if (accepted && !isClosed) emit(state.copyWith(goalPaused: paused));
    return accepted;
  }

  /// Cancels one background work item (web `cancelBackgroundWork`).
  Future<bool> cancelBackgroundWork(String workId) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) return false;
    final result = await ConversationCommandService(
      bridge: bridge,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      sessionId: task.taskId,
    ).cancelBackgroundWork(workId).timeout(_interactiveCallTimeout);
    if (ConversationCommandService.isAccepted(result) && !isClosed) {
      emit(state.copyWith(
        backgroundWorks: state.backgroundWorks
            .where((w) => w.workId != workId)
            .toList(growable: false),
      ));
    }
    return ConversationCommandService.isAccepted(result);
  }

  void _setPendingInteractions(List<PendingInteraction> interactions) {
    _pendingInteractions = interactions;
    if (!isClosed) {
      emit(state.copyWith(pendingInteractions: interactions));
    }
  }

  /// Answers a blocking permission / user-input interaction (web
  /// `resolveInteraction`). On success the interaction is removed locally.
  Future<bool> resolveInteraction(
    String interactionId,
    InteractionAnswer answer, {
    bool pauseAutoResolution = true,
  }) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) return false;
    final service = ConversationCommandService(
      bridge: bridge,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      sessionId: task.taskId,
    );
    if (pauseAutoResolution &&
        _pendingInteractions.any((i) => i.interactionId == interactionId)) {
      // Web `QRt`/`w1`: pause auto-resolution on first user interaction so
      // the desktop timer cannot close the prompt before the answer lands.
      unawaited(
        service
            .snoozeInteractionAutoResolution(interactionId)
            .catchError((Object _) => const {}),
      );
    }
    final result = await service
        .resolveInteraction(interactionId, answer)
        .timeout(_interactiveCallTimeout);
    final accepted = ConversationCommandService.isAccepted(result);
    if (accepted) {
      _setPendingInteractions(
        _pendingInteractions
            .where((item) => item.interactionId != interactionId)
            .toList(growable: false),
      );
    }
    return accepted;
  }

  /// Pauses automatic resolution of an interaction (web
  /// `snoozeInteractionAutoResolution`).
  Future<bool> snoozeInteractionAutoResolution(String interactionId) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) return false;
    final result = await ConversationCommandService(
      bridge: bridge,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      sessionId: task.taskId,
    ).snoozeInteractionAutoResolution(interactionId).timeout(
          _interactiveCallTimeout,
        );
    return ConversationCommandService.isAccepted(result);
  }

  /// Web client fallback: `readSession` / `getTaskSnapshot` when the event
  /// stream has not delivered a snapshot yet.
  Future<void> _loadSnapshotViaReadSession({String? errorIfEmpty}) async {
    final bridge = _bridge;
    if (bridge == null || isClosed) return;
    if (state.status == ChatStatus.live && _store.messages.isNotEmpty) return;

    try {
      if (!bridge.isChannelReady) {
        await bridge.channelReady.timeout(_bridgeInitTimeout);
      }
      await _ensureSessionActive(bridge);
      if (isClosed) return;

      Object? raw;
      try {
        raw = await _readSession(bridge);
      } catch (e) {
        if (!isSessionInactiveIpcError(e)) rethrow;
        raw = await _getTaskSnapshot(bridge);
      }
      if (isClosed) return;

      final snapshot = asStringKeyedMap(raw);
      if (snapshot == null) {
        if (errorIfEmpty != null) {
          emit(state.copyWith(status: ChatStatus.error, error: errorIfEmpty));
        }
        return;
      }

      _store.applySnapshot(snapshot);
      _applyPendingInteractionsFromSnapshot(snapshot);
      _applyActivityFromSnapshot(snapshot);
      _emitNow();
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(status: ChatStatus.error, error: _describeError(e)));
    }
  }

  Future<Object?> _readSession(RpcBridge bridge) {
    return bridge.call(
      RpcChannels.session,
      'readSession',
      {
        ..._sessionScope(),
        'deliveryKind': 'desktop-continuous',
      },
    ).timeout(_rpcTimeout);
  }

  Future<Object?> _getTaskSnapshot(RpcBridge bridge) {
    return bridge.call(
      RpcChannels.task,
      'getTaskSnapshot',
      {
        'taskId': task.taskId,
        'workspacePath': task.workspacePath,
        if (workspaceIdentity != null && workspaceIdentity!.trim().isNotEmpty)
          'workspaceIdentity': workspaceIdentity!.trim(),
        'clientMode': 'desktop-continuous',
      },
    ).timeout(_rpcTimeout);
  }

  /// Human-readable status text: raw [TimeoutException] strings are noisy.
  static String _describeError(Object e) => e is TimeoutException
      ? 'Timed out waiting for the desktop'
      : e.toString();

  bool _hasMoreHistory = true;
  bool _loadingEarlier = false;
  String? _oldestRowId;

  bool get hasMoreHistory => _hasMoreHistory;
  bool get isLoadingEarlier => _loadingEarlier;

  /// Loads an earlier page of messages (web `conversationRowsRangeV4`).
  ///
  /// Falls back to `zcode-session.readSession` when the desktop does not
  /// expose the V4 rows-range method. Repeated calls with no new rows stop
  /// the pagination gracefully.
  Future<bool> loadEarlierMessages() async {
    final bridge = _bridge;
    if (bridge == null || _loadingEarlier || !_hasMoreHistory) return false;
    _loadingEarlier = true;
    if (!isClosed) emit(state.copyWith(isLoadingEarlier: true));
    try {
      final arg = <String, dynamic>{
        'workspacePath': task.workspacePath,
        'sessionId': task.taskId,
        'limit': 60,
        if (_oldestRowId != null) 'beforeRowId': _oldestRowId,
      };
      Object? raw;
      try {
        raw = await bridge.call(
          RpcChannels.agent,
          'conversationRowsRangeV4',
          arg,
        ).timeout(_rpcTimeout);
      } catch (_) {
        raw = await _readSession(bridge);
      }
      final map = asStringKeyedMap(raw);
      final rows = (map?['rows'] ?? map?['messages'] ?? raw) as List<dynamic>?;
      if (rows == null || rows.isEmpty) {
        _hasMoreHistory = false;
        if (!isClosed) emit(state.copyWith(hasMoreHistory: false));
        return false;
      }
      final before = _store.messages.length;
      final older = parseSnapshotMessages({'messages': rows});
      _store.prependOlderMessages(older);
      final after = _store.messages.length;
      final firstRow = asStringKeyedMap(rows.first);
      final firstRowId = firstRow?['rowId']?.toString();
      if (firstRowId != null && firstRowId != _oldestRowId) {
        _oldestRowId = firstRowId;
      }
      if (after == before) _hasMoreHistory = false;
      if (!isClosed) {
        emit(state.copyWith(hasMoreHistory: _hasMoreHistory));
      } else {
        _emitNow();
      }
      return after > before;
    } catch (_) {
      _hasMoreHistory = false;
      if (!isClosed) emit(state.copyWith(hasMoreHistory: false));
      return false;
    } finally {
      _loadingEarlier = false;
      if (!isClosed) emit(state.copyWith(isLoadingEarlier: false));
    }
  }

  /// Sets the follow-up delivery mode (`queue` / `guide`) (web
  /// `setFollowupMode`).
  Future<bool> setFollowupMode(String mode) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) return false;
    final result = await ConversationCommandService(
      bridge: bridge,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      sessionId: task.taskId,
    ).setFollowupMode(mode).timeout(_interactiveCallTimeout);
    return ConversationCommandService.isAccepted(result);
  }

  /// Edits and re-sends the last user query (web `editUserQuery`).
  Future<bool> editLastUserQuery(String newText) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) return false;
    final lastUser = _store.messages
        .where((m) => m.role == ChatRole.user)
        .where((m) => !m.messageId.startsWith('local_'))
        .lastWhere((_) => true, orElse: () => _store.messages.last);
    final target = <String, dynamic>{
      if (lastUser.messageId.isNotEmpty) 'messageId': lastUser.messageId,
      'rowId': lastUser.messageId,
    };
    final result = await ConversationCommandService(
      bridge: bridge,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      sessionId: task.taskId,
    ).editUserQuery(target: target, newText: newText.trim()).timeout(
          _interactiveCallTimeout,
        );
    final accepted = ConversationCommandService.isAccepted(result);
    if (accepted) refresh();
    return accepted;
  }

  /// Stops the active generation (web `stop` command).
  Future<bool> stopGeneration() async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) return false;
    final result = await ConversationCommandService(
      bridge: bridge,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      sessionId: task.taskId,
    ).stopGeneration().timeout(_interactiveCallTimeout);
    final accepted = ConversationCommandService.isAccepted(result);
    if (accepted) {
      _running = false;
      _emitNow();
    }
    return accepted;
  }

  RpcBridge? get bridgeForAttachments => _bridge;

  /// Wraps [RpcBridge.call] with [_interactiveCallTimeout] so a silent
  /// relay surfaces an error instead of hanging the calling screen.
  RpcBridgeCall _timedCall(RpcBridge bridge) =>
      (channel, method, [arg]) =>
          bridge.call(channel, method, arg).timeout(_interactiveCallTimeout);

  void _trackRunning(Object? rawType) {
    switch (rawType) {
      case 'turn.started':
        _running = true;
      case 'turn.completed':
      case 'turn.failed':
        _running = false;
        unawaited(_reconcileViaReadSession());
    }
  }

  /// Coalesce rapid deltas into ~15fps UI updates.
  void _emitDebounced() {
    if (_emitDebounce?.isActive ?? false) return;
    _emitDebounce = Timer(const Duration(milliseconds: 66), _emitNow);
  }

  void _emitNow() {
    _bridgeInitTimer?.cancel();
    _snapshotFallbackTimer?.cancel();
    emit(state.copyWith(
      status: ChatStatus.live,
      messages: _store.messages,
      isTaskRunning: _running,
      error: null,
    ));
  }

  void _startReconcile() {
    _reconcileTimer?.cancel();
    _reconcileTimer = Timer.periodic(_reconcileInterval, (_) {
      if (!_running) unawaited(_reconcileViaReadSession());
    });
  }

  /// Pulls an authoritative snapshot via RPC instead of re-subscribing.
  /// Re-subscribe during an active turn can replay a partial snapshot and
  /// duplicate or split turns in the UI.
  Future<void> _reconcileViaReadSession() async {
    final bridge = _bridge;
    if (bridge == null || isClosed || _reconciling) return;
    _reconciling = true;
    try {
      if (!bridge.isChannelReady) {
        await bridge.channelReady.timeout(_bridgeInitTimeout);
      }
      if (isClosed) return;

      Object? raw;
      try {
        raw = await _readSession(bridge);
      } catch (e) {
        if (!isSessionInactiveIpcError(e)) rethrow;
        raw = await _getTaskSnapshot(bridge);
      }
      if (isClosed) return;

      final snapshot = asStringKeyedMap(raw);
      if (snapshot == null) return;

      _store.applySnapshot(snapshot);
      _emitNow();
    } catch (_) {
      // Keep streaming deltas if reconcile fails mid-session.
    } finally {
      _reconciling = false;
    }
  }

  /// Re-subscribe with includeSnapshot to pull an authoritative snapshot.
  void _requestSnapshot() {
    if (_running) {
      unawaited(_reconcileViaReadSession());
      return;
    }
    final bridge = _bridge;
    if (bridge == null) return;
    final oldId = _listenerId;
    if (oldId != null) bridge.disposeListener(oldId);
    _subscribed = false;
    _subscribe();
  }

  /// Manual refresh (pull-to-refresh).
  void refresh() => _requestSnapshot();

  /// Issues an RPC on the active chat bridge (shared with git/model calls).
  Future<Object?> bridgeCall(String channel, String method, [Object? arg]) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) {
      throw StateError('Chat bridge is not ready');
    }
    return _timedCall(bridge)(channel, method, arg);
  }

  /// Loads composer model/mode defaults over the chat bridge (single bridge).
  Future<ComposerSettingsSnapshot> loadComposerSettings() async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) {
      throw StateError('Chat bridge is not ready');
    }
    final provider =
        task.provider.trim().isNotEmpty ? task.provider : 'glm';
    return ModelProviderCatalog(_relay).loadUsingCall(
      call: _timedCall(bridge),
      workspacePath: task.workspacePath,
      provider: provider,
      allowDefaultSelection: false,
    );
  }

  /// Sends a follow-up user message in the active task.
  ///
  /// Pass [model], [mode], and [thoughtLevel] only when the user explicitly
  /// changed composer settings on mobile; otherwise the desktop selection is
  /// preserved (web: `...y?{model:y}:{}`).
  Future<void> sendFollowUp({
    required String content,
    String? mode,
    String? thoughtLevel,
    String? model,
  }) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) {
      throw StateError('Chat bridge is not ready');
    }

    final text = content.trim();
    if (text.isEmpty) return;

    _relay.updateMobileViewState(
      task.workspacePath,
      activeTaskId: task.taskId,
    );

    final ids = TaskFactory.newPromptIds();
    _store.appendUserMessage(text, messageId: ids.messageId);
    _running = true;
    _emitNow();

    await _resumeSessionForSend(bridge);

    final provider =
        task.provider.trim().isNotEmpty ? task.provider.trim() : null;

    await TaskFactory.sendFollowUpPrompt(
      call: bridge.call,
      taskId: task.taskId,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      provider: provider,
      content: text,
      mode: mode,
      thoughtLevel: thoughtLevel,
      model: model,
      messageIds: ids,
    );

    _running = true;
    emit(state.copyWith(isTaskRunning: true, error: null));
  }

  /// Like/dislike toggle for a completed assistant turn.
  Future<void> setAssistantFeedback({
    required int turnIndex,
    required String? feedback,
  }) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) {
      throw StateError('Chat bridge is not ready');
    }
    final service = TaskService(_relay, call: _timedCall(bridge));
    final messages = await service.setAssistantMessageFeedback(
      taskId: task.taskId,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      turnIndex: turnIndex,
      feedback: feedback,
    );
    if (isClosed) return;
    if (messages != null && messages.isNotEmpty) {
      _store.applySnapshot({'messages': messages});
      _emitNow();
    }
  }

  /// Forks the session after [turnIndex] and returns the new task metadata.
  Future<RemoteTask> forkAfterTurn({
    required int turnIndex,
    String? messageId,
  }) async {
    final bridge = _bridge;
    if (bridge == null || !bridge.isChannelReady) {
      throw StateError('Chat bridge is not ready');
    }
    final service = SessionService(_relay, call: _timedCall(bridge));
    return service.forkAfterTurn(
      sessionId: task.taskId,
      workspacePath: task.workspacePath,
      workspaceIdentity: workspaceIdentity,
      turnIndex: turnIndex,
      messageId: messageId,
      sourceTask: task,
    );
  }

  void _teardown() {
    _emitDebounce?.cancel();
    _reconcileTimer?.cancel();
    _bridgeInitTimer?.cancel();
    _snapshotFallbackTimer?.cancel();
    _rebuildTimer?.cancel();
    _rebuildTimer = null;
    _rebuildSub?.cancel();
    _rebuildSub = null;
    _initSub?.cancel();
    final bridge = _bridge;
    final id = _listenerId;
    if (bridge != null && id != null) bridge.disposeListener(id);
    if (bridge != null) {
      _relay.closeBridge(bridge);
      bridge.dispose();
    }
    _bridge = null;
  }

  @override
  Future<void> close() {
    _teardown();
    return super.close();
  }
}
