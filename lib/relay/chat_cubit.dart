import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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

/// Drives a single task's chat: opens an RPC bridge, subscribes to the
/// session event stream, renders the snapshot, and refreshes on live events.
///
/// The desktop's raw stream ([RpcEvents.dynamicSessionEvent]) delivers a full
/// `snapshot` followed by incremental `session.event`s. Rather than reimplement
/// the web client's delta projection, we render the snapshot and, when live
/// events arrive for a running task, debounce a fresh snapshot request. This
/// is simpler and robust; true incremental rendering is a future improvement.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit({required RelayClient relay, required this.task})
      : _relay = relay, // ignore: prefer_initializing_formals
        super(const ChatState());

  final RelayClient _relay;
  final RemoteTask task;

  RpcBridge? _bridge;
  StreamSubscription<void>? _initSub;
  Timer? _refreshDebounce;
  int? _listenerId;

  void start() {
    emit(state.copyWith(status: ChatStatus.connecting, error: null));
    final bridge = _relay.openBridge(task.workspacePath, taskId: task.taskId);
    _bridge = bridge;
    emit(state.copyWith(status: ChatStatus.waitingBridge));

    _initSub = bridge.onInitialize.listen((_) => _subscribe());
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
  }

  void _onSessionEvent(Object? data) {
    if (data is! Map<String, dynamic>) return;

    switch (data['type']) {
      case SessionEventType.snapshot:
        final messages = parseSnapshotMessages(data['snapshot']);
        emit(state.copyWith(
          status: ChatStatus.live,
          messages: messages,
          isTaskRunning: task.isRunning,
          error: null,
        ));
      case SessionEventType.sessionEvent:
        // A live delta arrived; debounce a fresh snapshot to stay current.
        _scheduleRefresh();
    }
  }

  void _scheduleRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 700), _resubscribe);
  }

  /// Re-subscribe to pull a fresh snapshot (includeSnapshot: true).
  void _resubscribe() {
    final bridge = _bridge;
    if (bridge == null) return;
    final oldId = _listenerId;
    if (oldId != null) bridge.disposeListener(oldId);
    _subscribe();
  }

  /// Manual refresh (pull-to-refresh).
  void refresh() => _resubscribe();

  void _teardown() {
    _refreshDebounce?.cancel();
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
