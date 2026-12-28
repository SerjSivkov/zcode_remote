import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/task_usage.dart';

void main() {
  test('parses web usage schema with cache and cost', () {
    final usage = TaskUsage.fromSnapshot({
      'usage': {
        'used': 42000,
        'size': 200000,
        'cost': {'amount': 0.0123, 'currency': 'USD'},
        'cache': {
          'inputTokens': 18000,
          'cacheReadTokens': 12000,
          'cacheWriteTokens': 3000,
          'hitRate': 0.8,
        },
      },
    });
    expect(usage, isNotNull);
    expect(usage!.inputTokens, 18000);
    expect(usage.cacheReadTokens, 12000);
    expect(usage.cacheWriteTokens, 3000);
    expect(usage.totalTokens, 18000);
    expect(usage.usedContext, 42000);
    expect(usage.contextSize, 200000);
    expect(usage.costAmount, 0.0123);
    expect(usage.costCurrency, 'USD');
    expect(usage.formatSummary(), contains('18k tok'));
    expect(usage.formatSummary(), contains('21% ctx'));
    expect(usage.formatSummary(), contains('0.0123 USD'));
  });

  test('parses workflow spentTokens and returns null for empty usage', () {
    final usage = TaskUsage.fromSnapshot({'spentTokens': 15400});
    expect(usage, isNotNull);
    expect(usage!.totalTokens, 15400);
    expect(usage.formatSummary(), contains('15.4k tok'));
    expect(TaskUsage.fromSnapshot({'usage': {}}), isNull);
  });
}
