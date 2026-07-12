import 'dart:async';

import 'relay_client.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';
import 'workspace_composer_session.dart';

/// A local git branch from `git.getLocalBranches`.
class GitBranchInfo {
  const GitBranchInfo({
    required this.name,
    this.isCurrent = false,
  });

  final String name;
  final bool isCurrent;
}

/// Result of `git.getLocalBranches({ workspacePath })`.
class GitBranchesResult {
  const GitBranchesResult({
    required this.branches,
    this.currentBranch,
  });

  final List<GitBranchInfo> branches;
  final String? currentBranch;

  String? get effectiveCurrent {
    final current = currentBranch?.trim();
    if (current != null && current.isNotEmpty) return current;
    for (final b in branches) {
      if (b.isCurrent) return b.name;
    }
    return branches.isNotEmpty ? branches.first.name : null;
  }
}

/// Thin RPC client for the desktop `git` channel (branch switcher).
class GitService {
  GitService(this._relay, {WorkspaceComposerSession? session})
      : _session = session;

  final RelayClient _relay;
  final WorkspaceComposerSession? _session;

  Future<GitBranchesResult> getLocalBranches({
    required String workspacePath,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    final session = _session;
    if (session != null) {
      return _getLocalBranchesOnSession(session, workspacePath);
    }
    return _withBridge(workspacePath, initializeTimeout, (bridge) async {
      final raw = await bridge.call(
        RpcChannels.git,
        'getLocalBranches',
        {'workspacePath': workspacePath},
      );
      return parseBranches(raw);
    });
  }

  Future<void> switchBranch({
    required String workspacePath,
    required String targetBranchName,
    Duration initializeTimeout = const Duration(seconds: 20),
  }) {
    final session = _session;
    if (session != null) {
      return _switchBranchOnSession(
        session,
        workspacePath: workspacePath,
        targetBranchName: targetBranchName,
      );
    }
    return _withBridge(workspacePath, initializeTimeout, (bridge) async {
      _applySwitchResult(
        await bridge.call(
          RpcChannels.git,
          'switchBranch',
          {
            'workspacePath': workspacePath,
            'targetBranchName': targetBranchName,
          },
        ),
      );
    });
  }

  Future<void> createBranchAndSwitch({
    required String workspacePath,
    required String branchName,
    Duration initializeTimeout = const Duration(seconds: 20),
  }) {
    final session = _session;
    if (session != null) {
      return _createBranchOnSession(
        session,
        workspacePath: workspacePath,
        branchName: branchName,
      );
    }
    return _withBridge(workspacePath, initializeTimeout, (bridge) async {
      _applySwitchResult(
        await bridge.call(
          RpcChannels.git,
          'createBranchAndSwitch',
          {
            'workspacePath': workspacePath,
            'branchName': branchName,
          },
        ),
      );
    });
  }

  Future<GitBranchesResult> _getLocalBranchesOnSession(
    WorkspaceComposerSession session,
    String workspacePath,
  ) async {
    final raw = await session.call(
      RpcChannels.git,
      'getLocalBranches',
      {'workspacePath': workspacePath},
    );
    return parseBranches(raw);
  }

  Future<void> _switchBranchOnSession(
    WorkspaceComposerSession session, {
    required String workspacePath,
    required String targetBranchName,
  }) async {
    _applySwitchResult(
      await session.call(
        RpcChannels.git,
        'switchBranch',
        {
          'workspacePath': workspacePath,
          'targetBranchName': targetBranchName,
        },
      ),
    );
  }

  Future<void> _createBranchOnSession(
    WorkspaceComposerSession session, {
    required String workspacePath,
    required String branchName,
  }) async {
    _applySwitchResult(
      await session.call(
        RpcChannels.git,
        'createBranchAndSwitch',
        {
          'workspacePath': workspacePath,
          'branchName': branchName,
        },
      ),
    );
  }

  Future<T> _withBridge<T>(
    String workspacePath,
    Duration initializeTimeout,
    Future<T> Function(RpcBridge bridge) run,
  ) async {
    final bridge = _relay.openBridge(workspacePath);
    try {
      if (!bridge.isInitialized) {
        await bridge.onInitialize.first.timeout(initializeTimeout);
      }
      return await run(bridge);
    } on TimeoutException {
      throw StateError('Timed out waiting for workspace bridge Initialize');
    } finally {
      bridge.dispose();
      _relay.closeBridge(bridge);
    }
  }

  static void _applySwitchResult(Object? raw) {
    if (raw is! Map) return;
    final map = Map<String, dynamic>.from(raw);
    if (map['ok'] == false) {
      final message = map['message']?.toString() ??
          map['detail']?.toString() ??
          map['issues']?.toString() ??
          'Git branch operation failed';
      throw StateError(message);
    }
  }

  static GitBranchesResult parseBranches(Object? raw) {
    if (raw is List) {
      return parseBranches({'branches': raw});
    }
    if (raw is! Map) {
      return const GitBranchesResult(branches: []);
    }
    final map = Map<String, dynamic>.from(raw);
    if (map['result'] is Map) {
      return parseBranches(map['result']);
    }
    if (map['data'] is Map) {
      return parseBranches(map['data']);
    }

    final current = (map['currentBranch'] ??
            map['currentBranchName'] ??
            map['branchName'])
        ?.toString()
        .trim();
    final list =
        map['branches'] ?? map['localBranches'] ?? map['branchList'];
    if (list is! List) {
      return GitBranchesResult(
        branches: const [],
        currentBranch: (current != null && current.isNotEmpty) ? current : null,
      );
    }

    final branches = <GitBranchInfo>[];
    for (final item in list) {
      if (item is String) {
        final name = item.trim();
        if (name.isEmpty) continue;
        branches.add(
          GitBranchInfo(
            name: name,
            isCurrent: current != null && name == current,
          ),
        );
        continue;
      }
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final name = (m['name'] ??
              m['branchName'] ??
              m['ref'] ??
              m['label'] ??
              '')
          .toString()
          .trim();
      if (name.isEmpty) continue;
      final isCurrent = m['isCurrent'] == true ||
          (current != null && current.isNotEmpty && name == current);
      branches.add(GitBranchInfo(name: name, isCurrent: isCurrent));
    }

    return GitBranchesResult(
      branches: branches,
      currentBranch: (current != null && current.isNotEmpty) ? current : null,
    );
  }
}
