import 'dart:async';

import 'relay_client.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';
import 'workspace_composer_session.dart';

/// RPC call delegate for an already-open bridge (e.g. chat session).
typedef RpcBridgeCall = Future<Object?> Function(
  String channel,
  String method, [
  Object? arg,
]);

/// A local git branch from `git.getLocalBranches`.
class GitBranchInfo {
  const GitBranchInfo({
    required this.name,
    this.isCurrent = false,
  });

  final String name;
  final bool isCurrent;
}

/// One changed file from `git.getChanges` / `git.refresh`.
class GitChangeInfo {
  const GitChangeInfo({
    required this.path,
    required this.workspaceRelativePath,
    required this.kind,
    required this.added,
    required this.removed,
  });

  final String path;
  final String workspaceRelativePath;
  final String kind;
  final int added;
  final int removed;

  String get fileName {
    final trimmed = path.replaceAll(RegExp(r'/+$'), '');
    final slash = trimmed.lastIndexOf('/');
    return slash >= 0 ? trimmed.substring(slash + 1) : trimmed;
  }

  String get directory {
    final rel = workspaceRelativePath.replaceAll(RegExp(r'/+$'), '');
    final slash = rel.lastIndexOf('/');
    if (slash < 0) return '';
    return '${rel.substring(0, slash + 1)}';
  }
}

/// Result of `git.refresh({ workspacePath })`.
class GitRefreshResult {
  const GitRefreshResult({
    required this.unstagedChanges,
    required this.stagedChanges,
  });

  final List<GitChangeInfo> unstagedChanges;
  final List<GitChangeInfo> stagedChanges;
}

/// Result of `git.getDiff({ workspacePath, path, sourceId })`.
class GitFileDiffResult {
  const GitFileDiffResult({
    required this.path,
    required this.availability,
    this.patch,
    this.beforeContent,
    this.afterContent,
    this.summary,
  });

  final String path;
  final String availability;
  final String? patch;
  final String? beforeContent;
  final String? afterContent;
  final String? summary;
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
  GitService(
    this._relay, {
    WorkspaceComposerSession? session,
    RpcBridgeCall? call,
  })  : _session = session,
        _call = call {
    assert(
      session == null || call == null,
      'Provide either session or call, not both',
    );
  }

  final RelayClient _relay;
  final WorkspaceComposerSession? _session;
  final RpcBridgeCall? _call;

  Future<GitBranchesResult> getLocalBranches({
    required String workspacePath,
    Duration initializeTimeout = const Duration(seconds: 15),
  }) {
    final call = _call;
    if (call != null) {
      return _getLocalBranchesViaCall(call, workspacePath);
    }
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
    final call = _call;
    if (call != null) {
      return _switchBranchViaCall(
        call,
        workspacePath: workspacePath,
        targetBranchName: targetBranchName,
      );
    }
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
    final call = _call;
    if (call != null) {
      return _createBranchViaCall(
        call,
        workspacePath: workspacePath,
        branchName: branchName,
      );
    }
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

  /// Loads git summary + unstaged/staged file lists (`git.refresh`).
  Future<GitRefreshResult> refresh({
    required String workspacePath,
    bool includeIdentity = false,
    bool includeBranchComparison = false,
    Duration initializeTimeout = const Duration(seconds: 20),
  }) {
    final arg = {
      'workspacePath': workspacePath,
      'includeIdentity': includeIdentity,
      'includeBranchComparison': includeBranchComparison,
    };
    final call = _call;
    if (call != null) {
      return _refreshViaCall(call, arg);
    }
    final session = _session;
    if (session != null) {
      return _refreshOnSession(session, arg);
    }
    return _withBridge(workspacePath, initializeTimeout, (bridge) async {
      final raw = await bridge.call(RpcChannels.git, 'refresh', arg);
      return parseRefreshResult(raw);
    });
  }

  /// Lists changes for a review source (`unstaged` / `staged`).
  Future<List<GitChangeInfo>> getChanges({
    required String workspacePath,
    required String sourceId,
    Duration initializeTimeout = const Duration(seconds: 20),
  }) {
    final arg = {
      'workspacePath': workspacePath,
      'sourceId': sourceId,
    };
    final call = _call;
    if (call != null) {
      return _getChangesViaCall(call, arg);
    }
    final session = _session;
    if (session != null) {
      return _getChangesOnSession(session, arg);
    }
    return _withBridge(workspacePath, initializeTimeout, (bridge) async {
      final raw = await bridge.call(RpcChannels.git, 'getChanges', arg);
      return parseChanges(raw);
    });
  }

  /// Loads a single file diff for the review pane.
  Future<GitFileDiffResult> getDiff({
    required String workspacePath,
    required String path,
    required String sourceId,
    Duration initializeTimeout = const Duration(seconds: 25),
  }) {
    final arg = {
      'workspacePath': workspacePath,
      'path': path,
      'sourceId': sourceId,
    };
    final call = _call;
    if (call != null) {
      return _getDiffViaCall(call, arg);
    }
    final session = _session;
    if (session != null) {
      return _getDiffOnSession(session, arg);
    }
    return _withBridge(workspacePath, initializeTimeout, (bridge) async {
      final raw = await bridge.call(RpcChannels.git, 'getDiff', arg);
      return parseFileDiff(raw, fallbackPath: path);
    });
  }

  Future<GitRefreshResult> _refreshViaCall(
    RpcBridgeCall call,
    Map<String, dynamic> arg,
  ) async {
    final raw = await call(RpcChannels.git, 'refresh', arg);
    return parseRefreshResult(raw);
  }

  Future<GitRefreshResult> _refreshOnSession(
    WorkspaceComposerSession session,
    Map<String, dynamic> arg,
  ) async {
    final raw = await session.call(RpcChannels.git, 'refresh', arg);
    return parseRefreshResult(raw);
  }

  Future<List<GitChangeInfo>> _getChangesViaCall(
    RpcBridgeCall call,
    Map<String, dynamic> arg,
  ) async {
    final raw = await call(RpcChannels.git, 'getChanges', arg);
    return parseChanges(raw);
  }

  Future<List<GitChangeInfo>> _getChangesOnSession(
    WorkspaceComposerSession session,
    Map<String, dynamic> arg,
  ) async {
    final raw = await session.call(RpcChannels.git, 'getChanges', arg);
    return parseChanges(raw);
  }

  Future<GitFileDiffResult> _getDiffViaCall(
    RpcBridgeCall call,
    Map<String, dynamic> arg,
  ) async {
    final raw = await call(RpcChannels.git, 'getDiff', arg);
    return parseFileDiff(raw, fallbackPath: arg['path']?.toString() ?? '');
  }

  Future<GitFileDiffResult> _getDiffOnSession(
    WorkspaceComposerSession session,
    Map<String, dynamic> arg,
  ) async {
    final raw = await session.call(RpcChannels.git, 'getDiff', arg);
    return parseFileDiff(raw, fallbackPath: arg['path']?.toString() ?? '');
  }

  Future<GitBranchesResult> _getLocalBranchesViaCall(
    RpcBridgeCall call,
    String workspacePath,
  ) async {
    final raw = await call(
      RpcChannels.git,
      'getLocalBranches',
      {'workspacePath': workspacePath},
    );
    return parseBranches(raw);
  }

  Future<void> _switchBranchViaCall(
    RpcBridgeCall call, {
    required String workspacePath,
    required String targetBranchName,
  }) async {
    _applySwitchResult(
      await call(
        RpcChannels.git,
        'switchBranch',
        {
          'workspacePath': workspacePath,
          'targetBranchName': targetBranchName,
        },
      ),
    );
  }

  Future<void> _createBranchViaCall(
    RpcBridgeCall call, {
    required String workspacePath,
    required String branchName,
  }) async {
    _applySwitchResult(
      await call(
        RpcChannels.git,
        'createBranchAndSwitch',
        {
          'workspacePath': workspacePath,
          'branchName': branchName,
        },
      ),
    );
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

  static Map<String, dynamic>? _unwrapMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      if (map['result'] is Map) {
        return Map<String, dynamic>.from(map['result'] as Map);
      }
      if (map['data'] is Map) {
        return Map<String, dynamic>.from(map['data'] as Map);
      }
      return map;
    }
    return null;
  }

  static int _intField(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final v = map[key];
      if (v is int) return v;
      if (v is num) return v.round();
      if (v is String) {
        final parsed = int.tryParse(v);
        if (parsed != null) return parsed;
      }
    }
    return 0;
  }

  static String _kindFromCounts(int added, int removed, Object? rawKind) {
    final kind = rawKind?.toString().trim().toLowerCase();
    if (kind == 'added' || kind == 'deleted' || kind == 'modified') {
      return kind!;
    }
    if (added > 0 && removed == 0) return 'added';
    if (removed > 0 && added == 0) return 'deleted';
    return 'modified';
  }

  static GitChangeInfo? _parseChangeItem(Object? item) {
    if (item is! Map) return null;
    final map = Map<String, dynamic>.from(item);
    final path = (map['path'] ??
            map['stagePath'] ??
            map['filePath'] ??
            map['repoRelativePath'] ??
            map['workspaceRelativePath'] ??
            '')
        .toString()
        .trim();
    if (path.isEmpty) return null;
    final workspaceRelativePath = (map['workspaceRelativePath'] ??
            map['repoRelativePath'] ??
            path)
        .toString()
        .trim();
    final added = _intField(map, const [
      'added',
      'additions',
      'insertions',
      'linesAdded',
    ]);
    final removed = _intField(map, const [
      'removed',
      'deletions',
      'deleted',
      'linesRemoved',
    ]);
    return GitChangeInfo(
      path: path,
      workspaceRelativePath:
          workspaceRelativePath.isEmpty ? path : workspaceRelativePath,
      kind: _kindFromCounts(added, removed, map['kind']),
      added: added,
      removed: removed,
    );
  }

  /// Parses `git.getChanges` or change arrays from `git.refresh`.
  static List<GitChangeInfo> parseChanges(Object? raw) {
    if (raw is List) {
      return [
        for (final item in raw) if (_parseChangeItem(item) case final c?) c,
      ];
    }
    final map = _unwrapMap(raw);
    if (map == null) return const [];
    final list = map['changes'] ?? map['files'] ?? map['items'];
    if (list is List) return parseChanges(list);
    return const [];
  }

  static GitRefreshResult parseRefreshResult(Object? raw) {
    final map = _unwrapMap(raw);
    if (map == null) {
      return const GitRefreshResult(
        unstagedChanges: [],
        stagedChanges: [],
      );
    }
    return GitRefreshResult(
      unstagedChanges: parseChanges(map['unstagedChanges']),
      stagedChanges: parseChanges(map['stagedChanges']),
    );
  }

  static GitFileDiffResult parseFileDiff(
    Object? raw, {
    required String fallbackPath,
  }) {
    final map = _unwrapMap(raw);
    if (map == null) {
      return GitFileDiffResult(
        path: fallbackPath,
        availability: 'unavailable',
      );
    }
    final path = (map['path'] ?? fallbackPath).toString();
    return GitFileDiffResult(
      path: path,
      availability: (map['availability'] ?? 'unavailable').toString(),
      patch: map['patch']?.toString(),
      beforeContent: map['beforeContent']?.toString(),
      afterContent: map['afterContent']?.toString(),
      summary: map['summary']?.toString(),
    );
  }
}
