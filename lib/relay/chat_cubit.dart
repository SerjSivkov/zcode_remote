import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'message_store.dart';
import 'models/chat_message.dart';
import 'models/remote_task.dart';
import 'relay_client.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';

enum ChatStatus { connecting, waitingBridge, live, error }

class ChatState extends Equatable {
  const ChatState({
    this.status = ChatStatus.connecting,
    this.messages = const [],
    this.isTaskRunning = false,
    this.error,
  });

  final ChatStatus status;
  final List<ChatMessage> messages;
  final bool isTaskRunning;
  final String? error;

  ChatState copyWith({
    ChatStatus? status,
    List<ChatMessage>? messages,
    bool? isTaskRunning,
    Object? error = _sentinel,
  }) {
    return ChatState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      isTaskRunning: isTaskRunning ?? this.isTaskRunning,
      error: error == _sentinel ? this.error : error as String?,
    );
  }

  @override
  List<Object?> get props => [status, messages, isTaskRunning, error];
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
  ChatCubit({required RelayClient relay, required this.task})
      : _relay = relay, // ignore: prefer_initializing_formals
        super(const ChatState());

  final RelayClient _relay;
  final RemoteTask task;

  static const _reconcileInterval = Duration(seconds: 20);

  final MessageStore _store = MessageStore();
  RpcBridge? _bridge;
  StreamSubscription<void>? _initSub;
  StreamSubscription<FrameGap>? _gapSub;
  Timer? _emitDebounce;
  Timer? _reconcileTimer;
  int? _listenerId;
  bool _running = false;
  bool _recovering = false;

  void start() {
    emit(state.copyWith(status: ChatStatus.connecting, error: null));
    final bridge = _relay.openBridge(task.workspacePath, taskId: task.taskId);
    _bridge = bridge;
    _running = task.isRunning;
    emit(state.copyWith(status: ChatStatus.waitingBridge));
    _initSub = bridge.onInitialize.listen((_) => _subscribe());
    // A frame gap means we missed whole messages; recover with a fresh
    // snapshot instead of applying deltas onto a stale store.
    _gapSub = bridge.onGap.listen((_) => _recoverFromGap());
  }

  void _subscribe() {
    final bridge = _bridge;
    if (bridge == null) return;
    final arg = SessionSubscription(
      workspacePath: task.workspacePath,
      sessionId: task.taskId,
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
    if (data is! Map<String, dynamic>) return;

    switch (data['type']) {
      case SessionEventType.snapshot:
        _store.applySnapshot(data['snapshot']);
        _recovering = false;
        _emitNow();
      case SessionEventType.sessionEvent:
        final event = data['event'];
        if (event is Map<String, dynamic>) {
          _trackRunning(event['type']);
          final mutated = _store.applySessionEvent(event);
          if (mutated) _emitDebounced();
        }
    }
  }

  /// A gap was detected: pull a fresh snapshot to backfill missed messages.
  /// Guarded so a burst of gaps only triggers one recovery in flight.
  void _recoverFromGap() {
    if (_recovering) return;
    _recovering = true;
    _requestSnapshot();
  }

  void _trackRunning(Object? rawType) {
    switch (rawType) {
      case 'turn.started':
        _running = true;
      case 'turn.completed':
      case 'turn.failed':
        _running = false;
    }
  }

  /// Coalesce rapid deltas into ~15fps UI updates.
  void _emitDebounced() {
    if (_emitDebounce?.isActive ?? false) return;
    _emitDebounce = Timer(const Duration(milliseconds: 66), _emitNow);
  }

  void _emitNow() {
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
      if (_running) _requestSnapshot();
    });
  }

  /// Re-subscribe with includeSnapshot to pull an authoritative snapshot.
  void _requestSnapshot() {
    final bridge = _bridge;
    if (bridge == null) return;
    final oldId = _listenerId;
    if (oldId != null) bridge.disposeListener(oldId);
    _subscribe();
  }

  /// Manual refresh (pull-to-refresh).
  void refresh() => _requestSnapshot();

  void _teardown() {
    _emitDebounce?.cancel();
    _reconcileTimer?.cancel();
    _initSub?.cancel();
    _gapSub?.cancel();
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
