import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/zai_colors.dart';

/// One todo/step item from the desktop's plan/todo tracker.
class TodoStep {
  const TodoStep({
    required this.text,
    this.status = 'pending',
  });

  final String text;
  final String status;

  bool get isCompleted =>
      status == 'completed' || status == 'done' || status == 'settled';
  bool get isRunning => status == 'running' || status == 'in_progress';

  static List<TodoStep> fromJson(Object? raw) {
    if (raw is! List<dynamic>) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(
          (e) => TodoStep(
            text: (e['text'] ?? e['content'] ?? e['title'] ?? '').toString(),
            status: (e['status'] ?? 'pending').toString(),
          ),
        )
        .where((t) => t.text.trim().isNotEmpty)
        .toList(growable: false);
  }
}

/// Collapsible Todo / Steps card in the chat feed (web `messageStreamShowTodos`).
class TodoStepsCard extends StatefulWidget {
  const TodoStepsCard({
    super.key,
    required this.steps,
    this.initiallyExpanded = false,
  });

  final List<TodoStep> steps;
  final bool initiallyExpanded;

  @override
  State<TodoStepsCard> createState() => _TodoStepsCardState();
}

class _TodoStepsCardState extends State<TodoStepsCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    if (widget.steps.isEmpty) return const SizedBox.shrink();
    final done = widget.steps.where((s) => s.isCompleted).length;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.checklist_rounded,
                      size: 15, color: colors.foregroundSubtle),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.chatTodoSteps(done, widget.steps.length),
                      style: TextStyle(fontSize: 12, color: colors.foreground),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: colors.foregroundSubtle,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            const Divider(height: 1),
            for (final step in widget.steps)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      step.isCompleted
                          ? Icons.check_circle_outline_rounded
                          : step.isRunning
                              ? Icons.autorenew_rounded
                              : Icons.radio_button_unchecked_rounded,
                      size: 14,
                      color: step.isCompleted
                          ? colors.success
                          : colors.foregroundSubtlest,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        step.text,
                        style: TextStyle(
                          fontSize: 12,
                          color: step.isCompleted
                              ? colors.foregroundSubtle
                              : colors.foreground,
                          decoration: step.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
