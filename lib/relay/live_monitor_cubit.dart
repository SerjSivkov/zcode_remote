import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cubit/sessions_cubit.dart';
import '../data/secure_session_repository.dart';
import '../l10n/app_localizations.dart';
import '../data/snapshot_cache.dart';
import '../models/zcode_session.dart';
import 'models/remote_task.dart';
import 'relay_client.dart';
import 'zcode_auth.dart';
import 'task_notifications.dart';
import '../theme/web_ui_preferences.dart';
import '../utils/task_push_notifications.dart';
import '../utils/native_companion_bridge.dart';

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
    this._cache,
    required this._repository,
    required this._prefs,
  })  : super(const LiveMonitorState());

  ZcodeSession _session;

  ZcodeSession get session => _session;
  final SecureSessionRepository _repository;
  final SnapshotCache? _cache;
  final SharedPreferences _prefs;
  RelayClient? _client;
  TaskNotificationTracker _notifications = TaskNotificationTracker();
  final _companion = NativeCompanionBridge();
  final _auth = ZcodeAuthService();
  TaskPushNotifications? _pushNotifications;
  String? _jwt;
  Timer? _idleTimer;
  final _subs = <StreamSubscription<dynamic>>[];

  /// The active relay client (shared with the chat screen so it reuses the
  /// same authenticated connection). Null until [start] is called.
  RelayClient? get relay => _client;

  /// Session link for this monitor (used to open the WebView workspace).

  /// Initializes local push notifications with the current locale and binds
  /// them to status transitions from [TaskNotificationTracker].
  Future<void> enablePushNotifications(AppLocalizations l10n) async {
    final push = TaskPushNotifications(l10n);
    await push.initialize();
    _pushNotifications = push;
    // Do not restart the client: onNotify reads `_pushNotifications` on every
    // notification, so restarting would open a second simultaneous ws2 socket
    // for the same device_sid and trigger AUTH_FAILED on one of them.
  }

  Future<void> signIn() async {
    final session = await _auth.loadSession();
    _jwt = session?.jwt;
    start();
  }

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
      jwt: _jwt,
      deviceMid: _session.deviceId,
      appVersion: _session.appVersion,
    );
    _client = client;
    _notifications.dispose();
    final onNotify = _pushNotifications == null
        ? null
        : (TaskNotification n) => _pushNotifications!.show(
              n,
              enabled: WebUiPreferences(_prefs).notificationsEnabled,
            );
    _notifications = TaskNotificationTracker(onNotify: onNotify);
    _notifications.attach(client.snapshotStream);
    client.watchConnectivity();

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
      final running = snap.tasks.where((t) => t.status == TaskStatus.running).toList();
      final summary = running.isEmpty
          ? '${snap.tasks.length} tasks'
          : '${running.length} running · ${running.first.title}';
      unawaited(_companion.updateWidget(summary));
      if (running.isNotEmpty) {
        unawaited(_companion.updateWearStatus(
          taskTitle: running.first.title,
          status: 'running',
        ));
      }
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

  /// Refreshes the token-bearing link for this session without losing
  /// cached history, then restarts the relay connection.
  Future<AddOutcome> refreshToken(String link) async {
    final refreshed = _session.refreshedFrom(
      ZcodeSession.tryParse(link) ?? _session,
    );
    final sessions = await _repository.load();
    final parsed = ZcodeSession.tryParse(link);
    if (parsed == null) return AddOutcome.invalid;
    final index = sessions.indexWhere((s) => s.sid == parsed.sid);
    final AddOutcome outcome;
    if (index >= 0) {
      sessions[index] = sessions[index].refreshedFrom(parsed);
      outcome = AddOutcome.refreshed;
    } else {
      sessions.insert(0, parsed);
      outcome = AddOutcome.added;
    }
    await _repository.save(sessions);
    if (outcome == AddOutcome.invalid) return outcome;
    _session = refreshed;
    start();
    return outcome;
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
    _idleTimer?.cancel();
    _idleTimer = null;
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
