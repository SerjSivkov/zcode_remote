import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/secure_session_repository.dart';
import '../utils/session_organization.dart';
import '../models/zcode_session.dart';

part 'sessions_state.dart';

/// Manages the saved-sessions list: add/refresh from a pasted link, relabel,
/// mark opened, and delete. Persists every mutation via [SessionRepository].
class SessionsCubit extends Cubit<SessionsState> {
  SessionsCubit(this._repository, {Future<void> Function()? onReady})
      : _onReady = onReady,
        super(const SessionsState());

  final SecureSessionRepository _repository;
  final Future<void> Function()? _onReady;

  Future<void> loadSessions() async {
    await _onReady?.call();
    final sessions = _sorted(await _repository.load());
    emit(state.copyWith(status: SessionsStatus.ready, sessions: sessions));
  }

  /// Parse [rawLink] and either add a new session or refresh the token of an
  /// existing one (matched by `sid`). Returns what happened for UI feedback.
  Future<void> setArchived(String sid, bool archived) async {
    final next = [
      for (final s in state.sessions)
        s.sid == sid ? s.copyWith(archived: archived) : s,
    ];
    await _persist(next);
    emit(state.copyWith(sessions: _sorted(next)));
  }

  Future<void> importSessions(String raw) async {
    final imported = SessionOrganization.decodeImport(raw);
    final existing = {for (final s in state.sessions) s.sid: s};
    for (final s in imported) {
      existing[s.sid] = existing.containsKey(s.sid)
          ? existing[s.sid]!.refreshedFrom(s)
          : s;
    }
    final next = existing.values.toList();
    await _persist(next);
    emit(state.copyWith(sessions: _sorted(next)));
  }

  Future<AddOutcome> addOrRefreshFromLink(String rawLink) async {
    final parsed = ZcodeSession.tryParse(rawLink);
    if (parsed == null) return AddOutcome.invalid;

    final existingIndex =
        state.sessions.indexWhere((s) => s.sid == parsed.sid);

    final List<ZcodeSession> next;
    final AddOutcome outcome;
    if (existingIndex >= 0) {
      final refreshed =
          state.sessions[existingIndex].refreshedFrom(parsed);
      next = [...state.sessions]..[existingIndex] = refreshed;
      outcome = AddOutcome.refreshed;
    } else {
      next = [parsed, ...state.sessions];
      outcome = AddOutcome.added;
    }

    await _persist(next);
    return outcome;
  }

  Future<void> rename(String sid, String? label) async {
    final next = state.sessions
        .map((s) => s.sid == sid ? s.copyWith(label: label) : s)
        .toList();
    await _persist(next);
  }

  Future<void> markOpened(String sid) async {
    final next = state.sessions
        .map((s) =>
            s.sid == sid ? s.copyWith(lastOpenedAt: DateTime.now()) : s)
        .toList();
    await _persist(next);
  }

  Future<void> delete(String sid) async {
    final next = state.sessions.where((s) => s.sid != sid).toList();
    await _persist(next);
  }

  Future<void> _persist(List<ZcodeSession> sessions) async {
    final sorted = _sorted(sessions);
    emit(state.copyWith(sessions: sorted));
    await _repository.save(sorted);
  }

  /// Most-recently-active sessions first (last opened, else added).
  List<ZcodeSession> _sorted(List<ZcodeSession> sessions) {
    final copy = [...sessions];
    copy.sort((a, b) {
      final aTime = a.lastOpenedAt ?? a.addedAt;
      final bTime = b.lastOpenedAt ?? b.addedAt;
      return bTime.compareTo(aTime);
    });
    return copy;
  }
}
