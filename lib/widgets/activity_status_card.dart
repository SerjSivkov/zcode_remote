import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/zai_colors.dart';

/// Goal / workflow / subagent / background-work status surfaced by the web
/// conversation snapshot (`goal`, `workflowRuns`, `subagents`, `backgroundWorks`).
class ActivityStatusCard extends StatelessWidget {
  const ActivityStatusCard({
    super.key,
    required this.goal,
    required this.workflowRuns,
    required this.backgroundWorks,
    this.onPauseGoal,
    this.onResumeGoal,
    this.onCancelWork,
  });

  final String? goal;
  final List<WorkflowRunInfo> workflowRuns;
  final List<BackgroundWorkInfo> backgroundWorks;
  final VoidCallback? onPauseGoal;
  final VoidCallback? onResumeGoal;
  final ValueChanged<String>? onCancelWork;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    final hasGoal = goal != null && goal!.trim().isNotEmpty;
    if (!hasGoal && workflowRuns.isEmpty && backgroundWorks.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasGoal) ...[
            Row(
              children: [
                Icon(Icons.flag_outlined, size: 15, color: colors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    goal!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.foreground,
                    ),
                  ),
                ),
                if (onPauseGoal != null)
                  TextButton(
                    onPressed: onPauseGoal,
                    child: Text(l10n.chatGoalPause),
                  )
                else if (onResumeGoal != null)
                  TextButton(
                    onPressed: onResumeGoal,
                    child: Text(l10n.chatGoalResume),
                  ),
              ],
            ),
          ],
          for (final run in workflowRuns) ...[
            if (hasGoal || workflowRuns.first != run) const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.account_tree_outlined,
                    size: 14, color: colors.foregroundSubtle),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${run.name.isEmpty ? l10n.chatWorkflowRun : run.name} · ${run.status}',                    style: TextStyle(
                      fontSize: 12,
                      color: colors.foregroundSubtle,
                    ),
                  ),
                ),
              ],
            ),
          ],
          for (final work in backgroundWorks) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.workspace_premium_outlined,
                    size: 14, color: colors.foregroundSubtle),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${work.name.isEmpty ? work.kind : work.name} · ${work.status}',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.foregroundSubtle,
                    ),
                  ),
                ),
                if (work.status == 'running' && onCancelWork != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded,
                        size: 14, color: colors.destructive),
                    onPressed: () => onCancelWork?.call(work.workId),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class WorkflowRunInfo {
  const WorkflowRunInfo({
    required this.runId,
    required this.status,
    this.name = '',
    this.currentPhase,
  });

  final String runId;
  final String status;
  final String name;
  final String? currentPhase;

  static List<WorkflowRunInfo> fromJson(Object? raw) {
    final runs = raw is List<dynamic>
        ? raw
        : (raw is Map<String, dynamic> ? raw['runs'] as List<dynamic>? : null);
    if (runs == null) return const [];
    return runs
        .whereType<Map<String, dynamic>>()
        .map(
          (r) => WorkflowRunInfo(
            runId: (r['runId'] ?? '').toString(),
            status: (r['status'] ?? '').toString(),
            name: (r['name'] ?? r['phase'] ?? '').toString(),
            currentPhase: r['currentPhase']?.toString(),
          ),
        )
        .where((r) => r.runId.isNotEmpty)
        .toList(growable: false);
  }
}

class BackgroundWorkInfo {
  const BackgroundWorkInfo({
    required this.workId,
    required this.kind,
    required this.status,
    this.name = '',
  });

  final String workId;
  final String kind;
  final String status;
  final String name;

  static List<BackgroundWorkInfo> fromJson(Object? raw) {
    if (raw is! List<dynamic>) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(
          (w) => BackgroundWorkInfo(
            workId: (w['workId'] ?? w['childSessionId'] ?? '').toString(),
            kind: (w['kind'] ?? '').toString(),
            status: (w['status'] ?? '').toString(),
            name: (w['name'] ?? w['title'] ?? '').toString(),
          ),
        )
        .where((w) => w.workId.isNotEmpty)
        .toList(growable: false);
  }
}
