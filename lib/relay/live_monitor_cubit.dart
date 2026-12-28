import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/snapshot_cache.dart';
import '../models/zcode_session.dart';
import 'models/remote_task.dart';
import 'relay_client.dart';
import 'task_notifications.dart';

class LiveMonitorState extends Equatable {
  const LiveMonitorState({
    this.relayState = RelayState.idle,
    this.snapshot,
    this.lastUpdated,
    this.error,
    this.protocolMismatchVersion,
  });

  final RelayState relayState;
  final WorkspaceListSnapshot? snapshot;
  final DateTime? lastUpdated;
  final String? error;
  final String? protocolMismatchVersion;

  bool get hasData => snapshot != null;

  /// Tasks with active/running first, then by most recently updated.
  List<RemoteTask> get sortedTasks {
    final tasks = [...?snapshot?.tasks];
    tasks.sort(compareTasksByActivity);
    return tasks;
  }

  /// Tasks grouped by workspace (directory) for the collapsible Live view.
  List<WorkspaceGroup> get groupedWorkspaces {
    final snap = snapshot;
    if (snap == null) return const [];
    return groupTasksByWorkspace(snap.tasks, snap.workspaces);
  }

  LiveMonitorState copyWith({
    RelayState? relayState,
    WorkspaceListSnapshot? snapshot,
    DateTime? lastUpdated,
    Object? error = _sentinel,
    String? protocolMismatchVersion,
  }) {
    return LiveMonitorState(
      relayState: relayState ?? this.relayState,
      snapshot: snapshot ?? this.snapshot,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      error: error == _sentinel ? this.error : error as String?,
      protocolMismatchVersion:
          protocolMismatchVersion ?? this.protocolMismatchVersion,
    );
  }

  @override
  List<Object?> get props =>
      [relayState, snapshot, lastUpdated, error, protocolMismatchVersion];
}

const Object _sentinel = Object();

/// Drives a [RelayClient] for one session and exposes its live state.
class LiveMonitorCubit extends Cubit<LiveMonitorState> {
  LiveMonitorCubit(
    this._session, {
    SnapshotCache? cache,
  })  : _cache = cache,
        super(const LiveMonitorState());

  final ZcodeSession _session;
  final SnapshotCache? _cache;
  RelayClient? _client;
  final _notifications = TaskNotificationTracker();
  final _subs = <StreamSubscription<dynamic>>[];

  /// The active relay client (shared with the chat screen so it reuses the
  /// same authenticated connection). Null until [start] is called.
  RelayClient? get relay => _client;

  void start() {
    _teardownClient();
    final cached = _cache?.load(_session.sid);
    if (cached != null) {
      emit(state.copyWith(snapshot: cached, lastUpdated: DateTime.now()));
    }
    final host = Uri.tryParse(_session.url)?.host ?? 'zcode.z.ai';
    final client = RelayClient(
      host: host,
      deviceSid: _session.sid,
      passHash: _session.hash,
      deviceMid: _session.deviceId,
      appVersion: _session.appVersion,
    );
    _client = client;
    _notifications.attach(client.snapshotStream);

    _subs.add(client.stateStream.listen((s) {
      emit(state.copyWith(
        relayState: s,
        error: s == RelayState.failed ? state.error : null,
      ));
    }));
    _subs.add(client.snapshotStream.listen((snap) {
      emit(state.copyWith(
        snapshot: snap,
        lastUpdated: DateTime.now(),
        error: null,
      ));
      unawaited(_cache?.save(_session.sid, snap));
    }));
    _subs.add(client.errorStream.listen((e) {
      emit(state.copyWith(error: e));
    }));

    client.connect();
  }

  void reportProtocolMismatch(String version) {
    if (!isClosed) {
      emit(state.copyWith(protocolMismatchVersion: version));
    }
  }

  void refresh() => _client?.refresh();

  void reconnect() {
    emit(state.copyWith(error: null));
    _client?.connect();
  }

  void _teardownClient() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _notifications.dispose();
    _client?.dispose();
    _client = null;
  }

  @override
  Future<void> close() {
    _teardownClient();
    return super.close();
  }
}
