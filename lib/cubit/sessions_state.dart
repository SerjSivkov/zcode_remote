part of 'sessions_cubit.dart';

enum SessionsStatus { initial, ready }

/// Outcome of trying to add or refresh a session from a pasted link.
enum AddOutcome { added, refreshed, invalid }

class SessionsState extends Equatable {
  const SessionsState({
    this.status = SessionsStatus.initial,
    this.sessions = const [],
  });

  final SessionsStatus status;
  final List<ZcodeSession> sessions;

  bool get isEmpty => sessions.isEmpty;

  SessionsState copyWith({
    SessionsStatus? status,
    List<ZcodeSession>? sessions,
  }) {
    return SessionsState(
      status: status ?? this.status,
      sessions: sessions ?? this.sessions,
    );
  }

  @override
  List<Object?> get props => [status, sessions];
}
