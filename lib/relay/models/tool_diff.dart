import 'package:equatable/equatable.dart';

/// Kind of a single diff line, drives its highlight colour.
enum DiffLineKind { context, added, removed, hunk }

/// One line of a rendered diff.
class DiffLine extends Equatable {
  const DiffLine(this.kind, this.text);

  final DiffLineKind kind;
  final String text;

  @override
  List<Object?> get props => [kind, text];
}

/// A highlightable diff: an ordered list of lines plus an optional file path
/// and add/remove counts for the header.
class ToolDiff extends Equatable {
  const ToolDiff({required this.lines, this.filePath})
      : assert(lines.length >= 0);

  final List<DiffLine> lines;
  final String? filePath;

  int get added =>
      lines.where((l) => l.kind == DiffLineKind.added).length;
  int get removed =>
      lines.where((l) => l.kind == DiffLineKind.removed).length;

  bool get isEmpty => lines.isEmpty;

  @override
  List<Object?> get props => [lines, filePath];
}

/// Longest sensible diff we render inline; guards against huge files.
const int _maxDiffLines = 250;

/// Builds a [ToolDiff] for a tool call from its input map, or null if the tool
/// isn't a file edit / doesn't carry diffable data.
///
/// Recognises the common edit shapes:
///  * Edit:      {file_path, old_string, new_string}
///  * MultiEdit: {file_path, edits:[{old_string, new_string}, ...]}
///  * Write:     {file_path, content}   (whole file shown as additions)
///  * camelCase variants (oldString/newString/filePath) are also accepted.
ToolDiff? buildToolDiff(String toolName, Object? input, Object? output) {
  final map = input is Map<String, dynamic> ? input : const <String, dynamic>{};
  final filePath = _firstString(map, const ['file_path', 'filePath', 'path']);

  // MultiEdit: array of edits.
  final edits = map['edits'];
  if (edits is List && edits.isNotEmpty) {
    final lines = <DiffLine>[];
    for (final e in edits) {
      if (e is! Map<String, dynamic>) continue;
      final oldStr = _firstString(e, const ['old_string', 'oldString']);
      final newStr = _firstString(e, const ['new_string', 'newString']);
      if (oldStr == null && newStr == null) continue;
      if (lines.isNotEmpty) lines.add(const DiffLine(DiffLineKind.hunk, '@@'));
      lines.addAll(diffLines(oldStr ?? '', newStr ?? ''));
    }
    return lines.isEmpty ? null : _capped(ToolDiff(lines: lines, filePath: filePath));
  }

  // Edit: single old/new pair.
  final oldStr = _firstString(map, const ['old_string', 'oldString']);
  final newStr = _firstString(map, const ['new_string', 'newString']);
  if (oldStr != null || newStr != null) {
    final lines = diffLines(oldStr ?? '', newStr ?? '');
    return lines.isEmpty ? null : _capped(ToolDiff(lines: lines, filePath: filePath));
  }

  // Write / create: whole new file content shown as additions.
  final content = _firstString(map, const ['content', 'contents', 'text']);
  final isWrite = toolName.toLowerCase().contains('write') ||
      toolName.toLowerCase().contains('create');
  if (content != null && isWrite) {
    final lines = _splitKeepEmpty(content)
        .map((l) => DiffLine(DiffLineKind.added, l))
        .toList();
    return lines.isEmpty ? null : _capped(ToolDiff(lines: lines, filePath: filePath));
  }

  // Fallback: the output itself may be a unified diff (patch tools, git).
  if (output is String) {
    final parsed = parseUnifiedDiff(output);
    if (parsed != null) return _capped(parsed);
  }

  return null;
}

/// Parses a unified-diff-formatted string (`+`/`-`/` `/`@@` lines) into a
/// [ToolDiff]. Returns null if the text has no diff markers worth rendering.
ToolDiff? parseUnifiedDiff(String text) {
  final raw = text.split('\n');
  final lines = <DiffLine>[];
  String? filePath;
  var sawHunk = false;
  var changed = 0;

  for (final line in raw) {
    if (line.startsWith('+++ ')) {
      filePath ??= _stripDiffPath(line.substring(4));
      continue;
    }
    if (line.startsWith('--- ')) continue;
    if (line.startsWith('diff ') || line.startsWith('index ')) continue;
    if (line.startsWith('@@')) {
      sawHunk = true;
      lines.add(DiffLine(DiffLineKind.hunk, line));
      continue;
    }
    if (line.startsWith('+')) {
      changed++;
      lines.add(DiffLine(DiffLineKind.added, line.substring(1)));
    } else if (line.startsWith('-')) {
      changed++;
      lines.add(DiffLine(DiffLineKind.removed, line.substring(1)));
    } else if (line.startsWith(' ')) {
      lines.add(DiffLine(DiffLineKind.context, line.substring(1)));
    } else {
      lines.add(DiffLine(DiffLineKind.context, line));
    }
  }

  // Require at least one hunk header and a changed line to treat as a diff.
  if (!sawHunk || changed == 0) return null;
  return ToolDiff(lines: lines, filePath: filePath);
}

/// Computes a line-level diff between [oldText] and [newText] using an LCS
/// (longest-common-subsequence) backtrace. Unchanged lines become context,
/// with removals emitted before additions per aligned block.
List<DiffLine> diffLines(String oldText, String newText) {
  final a = _splitKeepEmpty(oldText);
  final b = _splitKeepEmpty(newText);

  // Guard: LCS is O(n*m); cap on pathologically large inputs by falling back
  // to a plain removed-then-added block.
  if (a.length * b.length > 250000) {
    return [
      for (final l in a) DiffLine(DiffLineKind.removed, l),
      for (final l in b) DiffLine(DiffLineKind.added, l),
    ];
  }

  final n = a.length;
  final m = b.length;
  // dp[i][j] = LCS length of a[i..] and b[j..].
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = a[i] == b[j]
          ? dp[i + 1][j + 1] + 1
          : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }

  final result = <DiffLine>[];
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (a[i] == b[j]) {
      result.add(DiffLine(DiffLineKind.context, a[i]));
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      result.add(DiffLine(DiffLineKind.removed, a[i]));
      i++;
    } else {
      result.add(DiffLine(DiffLineKind.added, b[j]));
      j++;
    }
  }
  while (i < n) {
    result.add(DiffLine(DiffLineKind.removed, a[i]));
    i++;
  }
  while (j < m) {
    result.add(DiffLine(DiffLineKind.added, b[j]));
    j++;
  }
  return result;
}

ToolDiff _capped(ToolDiff diff) {
  if (diff.lines.length <= _maxDiffLines) return diff;
  final kept = diff.lines.sublist(0, _maxDiffLines);
  kept.add(DiffLine(
    DiffLineKind.context,
    '… (${diff.lines.length - _maxDiffLines} строк скрыто)',
  ));
  return ToolDiff(lines: kept, filePath: diff.filePath);
}

/// Splits on newlines, preserving a trailing empty line only when meaningful.
List<String> _splitKeepEmpty(String s) {
  if (s.isEmpty) return const [];
  final parts = s.split('\n');
  // Drop a single trailing '' produced by a terminating newline.
  if (parts.length > 1 && parts.last.isEmpty) parts.removeLast();
  return parts;
}

String? _firstString(Map<String, dynamic> map, List<String> keys) {
  for (final k in keys) {
    final v = map[k];
    if (v is String) return v;
  }
  return null;
}

String _stripDiffPath(String p) {
  var s = p.trim();
  // Strip a/ b/ prefixes and trailing tab-timestamp git appends.
  final tab = s.indexOf('\t');
  if (tab >= 0) s = s.substring(0, tab);
  if (s.startsWith('a/') || s.startsWith('b/')) s = s.substring(2);
  return s;
}
