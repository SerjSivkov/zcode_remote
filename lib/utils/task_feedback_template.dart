import '../l10n/app_localizations.dart';

/// Pre-filled feedback body for "Report issue" (mirrors web `C6` template).
String buildTaskFeedbackDescription({
  required AppLocalizations l10n,
  required String taskTitle,
  required String taskId,
  required String workspacePath,
  String? taskSessionPath,
  String? taskLogPath,
}) {
  return [
    l10n.feedbackTaskHeading,
    '',
    l10n.feedbackTaskInfo,
    l10n.feedbackTaskTitleLine(taskTitle),
    l10n.feedbackTaskIdLine(taskId),
    l10n.feedbackTaskWorkspaceLine(workspacePath),
    if (taskSessionPath != null)
      l10n.feedbackTaskSessionPathLine(taskSessionPath),
    if (taskLogPath != null) l10n.feedbackTaskLogPathLine(taskLogPath),
    '',
    l10n.feedbackProblemSection,
    l10n.feedbackSupplementHint,
    '',
    l10n.feedbackExpectedResultSection,
    l10n.feedbackSupplementHint,
  ].join('\n');
}
