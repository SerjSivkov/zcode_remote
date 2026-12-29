import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../relay/git_service.dart';
import '../relay/ipc_codec.dart';
import '../relay/rpc_bridge.dart';
import '../relay/rpc_dictionary.dart';
import '../theme/zai_colors.dart';

/// One commit of the desktop's Git Graph (`git.getCommitGraph`).
class GitGraphCommit {
  const GitGraphCommit({
    required this.hash,
    required this.subject,
    this.author,
    this.authoredAtMs,
    this.refs = const [],
    this.parents = const [],
    this.files = const [],
  });

  final String hash;
  final String subject;
  final String? author;
  final int? authoredAtMs;
  final List<String> refs;
  final List<String> parents;
  final List<String> files;

  String get shortHash => hash.length > 8 ? hash.substring(0, 8) : hash;

  static GitGraphCommit? fromJson(Object? raw) {
    final map = asStringKeyedMap(raw) ?? const <String, dynamic>{};
    final hash = map['hash']?.toString();
    if (hash == null || hash.isEmpty) return null;
    final refs = (map?['refs'] as List<dynamic>? ?? const [])
        .map((r) => asStringKeyedMap(r)?['name']?.toString() ?? r.toString())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    return GitGraphCommit(
      hash: hash,
      subject: map?['subject']?.toString() ?? '',
      author: map?['author']?.toString(),
      authoredAtMs: map?['authoredAtMs'] is num
          ? (map?['authoredAtMs'] as num).toInt()
          : null,
      refs: refs,
      parents: (map?['parents'] as List<dynamic>? ?? const [])
          .map((p) => p.toString())
          .toList(growable: false),
      files: (map?['files'] as List<dynamic>? ?? const [])
          .map((f) => asStringKeyedMap(f)?['path']?.toString() ?? f.toString())
          .toList(growable: false),
    );
  }
}

class GitGraphResult {
  const GitGraphResult({required this.commits, this.hasMore = false});

  final List<GitGraphCommit> commits;
  final bool hasMore;

  static GitGraphResult fromJson(Object? raw) {
    final map = asStringKeyedMap(raw) ?? const {};
    final commits = (map?['commits'] as List<dynamic>? ?? const [])
        .map(GitGraphCommit.fromJson)
        .whereType<GitGraphCommit>()
        .toList(growable: false);
    return GitGraphResult(
      commits: commits,
      hasMore: map?['hasMore'] == true,
    );
  }
}

/// Loads the commit graph from the desktop `git` channel.
class GitGraphService {
  GitGraphService(this.bridge);

  final RpcBridge bridge;

  Future<GitGraphResult> load({
    required String workspacePath,
    int maxCount = 50,
    int skip = 0,
  }) async {
    final raw = await bridge.call(
      RpcChannels.git,
      'getCommitGraph',
      {
        'workspacePath': workspacePath,
        'maxCount': maxCount,
        'skip': skip,
      },
    );
    return GitGraphResult.fromJson(raw);
  }
}

/// Dialog showing the desktop Git commit graph with pagination.
class GitGraphDialog extends StatefulWidget {
  const GitGraphDialog({
    super.key,
    required this.service,
    required this.workspacePath,
    this.git,
  });

  final GitGraphService service;
  final String workspacePath;
  final GitService? git;

  @override
  State<GitGraphDialog> createState() => _GitGraphDialogState();
}

class _GitGraphDialogState extends State<GitGraphDialog> {
  final _commits = <GitGraphCommit>[];
  bool _loading = true;
  bool _hasMore = false;
  String? _error;
  GitGraphCommit? _selected;

  @override
  void initState() {
    super.initState();
    unawaited(_load(reset: true));
  }

  Future<void> _load({required bool reset}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _commits.clear();
    });
    try {
      final result = await widget.service.load(
        workspacePath: widget.workspacePath,
        skip: reset ? 0 : _commits.length,
      );
      if (!mounted) return;
      setState(() {
        _commits.addAll(result.commits);
        _hasMore = result.hasMore;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.account_tree_outlined, size: 18, color: colors.foreground),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.gitGraphTitle)),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: l10n.gitGraphRefresh,
            onPressed: () => _load(reset: true),
            icon: const Icon(Icons.refresh_rounded, size: 16),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 16),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: _error != null
            ? Center(child: Text(_error!, style: TextStyle(color: colors.destructive)))
            : ListView.builder(
                itemCount: _commits.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= _commits.length) {
                    return Padding(
                      padding: const EdgeInsets.all(12),
                      child: Center(
                        child: TextButton(
                          onPressed: _loading ? null : () => _load(reset: false),
                          child: Text(l10n.gitGraphLoadMore),
                        ),
                      ),
                    );
                  }
                  final commit = _commits[index];
                  final selected = _selected?.hash == commit.hash;
                  return ListTile(
                    dense: true,
                    selected: selected,
                    onTap: () => setState(() =>
                        _selected = selected ? null : commit),
                    leading: SizedBox(
                      width: 12,
                      child: Icon(
                        commit.parents.length > 1
                            ? Icons.merge_type_rounded
                            : Icons.circle_outlined,
                        size: 12,
                        color: colors.primary,
                      ),
                    ),
                    title: Text(
                      commit.subject.isEmpty
                          ? commit.shortHash
                          : commit.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      [
                        commit.shortHash,
                        if (commit.author != null) commit.author!,
                        ...commit.refs.take(3),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11),
                    ),
                    trailing: commit.refs.isEmpty
                        ? null
                        : Icon(Icons.flag_outlined,
                            size: 14, color: colors.warning),
                  );
                },
              ),
      ),
    );
  }
}
