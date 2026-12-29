import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/remote_task.dart';
import 'package:zcode_remote/utils/task_organize.dart';
import 'package:zcode_remote/l10n/app_localizations.dart';
import 'package:zcode_remote/theme/zai_colors.dart';
import 'package:zcode_remote/widgets/activity_status_card.dart';
import 'package:zcode_remote/widgets/todo_steps_card.dart';

void main() {
  testWidgets('ActivityStatusCard renders goal and workflow runs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ZaiColors.darkTheme(),
        home: const Scaffold(
          body: ActivityStatusCard(
            goal: 'Fix authentication',
            workflowRuns: [
              WorkflowRunInfo(runId: 'w1', status: 'running', name: 'Build'),
            ],
            backgroundWorks: [],
          ),
        ),
      ),
    );
    expect(find.text('Fix authentication'), findsOneWidget);
    expect(find.textContaining('Build'), findsOneWidget);
  });

  testWidgets('TodoStepsCard expands step list on tap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ZaiColors.darkTheme(),
        home: const Scaffold(
          body: TodoStepsCard(
            steps: [
              TodoStep(text: 'Read files', status: 'completed'),
              TodoStep(text: 'Apply patch', status: 'running'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Read files'), findsNothing);
    await tester.tap(find.byType(TodoStepsCard));
    await tester.pumpAndSettle();
    expect(find.text('Read files'), findsOneWidget);
    expect(find.text('Apply patch'), findsOneWidget);
  });

  testWidgets('groupTasksByTimeline buckets running tasks', (tester) async {
    final task = RemoteTask.fromJson({
      'taskId': 't1',
      'title': 'Fix bug',
      'displayStatus': 'running',
      'workspacePath': '/ws',
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
    final buckets = groupTasksByTimeline([task], TaskSortBy.updated);
    expect(buckets.expand((b) => b.tasks).toList(), hasLength(1));
  });
}
