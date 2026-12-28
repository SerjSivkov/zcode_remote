import 'dart:convert';

/// Usage metrics for one conversation / task (web `eg`, `Qh`, `Sg`).
///
/// Fields are optional because different desktop builds expose different
/// combinations (`usage` in snapshots, `usage-stats` IPC channel, or
/// `spentTokens` in workflow runs).
class TaskUsage {
  const TaskUsage({
    this.inputTokens,
    this.outputTokens,
    this.cacheReadTokens,
    this.cacheWriteTokens,
    this.spentTokens,
    this.usedContext,
    this.contextSize,
    this.costAmount,
    this.costCurrency,
    this.hitRate,
  });

  final int? inputTokens;
  final int? outputTokens;
  final int? cacheReadTokens;
  final int? cacheWriteTokens;
  final int? spentTokens;
  final int? usedContext;
  final int? contextSize;
  final double? costAmount;
  final String? costCurrency;
  final double? hitRate;

  int? get totalTokens {
    final input = inputTokens;
    final output = outputTokens;
    if (input != null && output != null) return input + output;
    return input ?? spentTokens;
  }

  bool get isEmpty =>
      totalTokens == null &&
      usedContext == null &&
      costAmount == null &&
      cacheReadTokens == null;

  static TaskUsage? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final cache = raw['cache'] is Map<String, dynamic>
        ? raw['cache'] as Map<String, dynamic>
        : <String, dynamic>{};
    final cost = raw['cost'] is Map<String, dynamic>
        ? raw['cost'] as Map<String, dynamic>
        : null;
    int? intOf(Object? v) => v is int
        ? v
        : (v is num ? v.toInt() : (v is String ? int.tryParse(v) : null));
    double? doubleOf(Object? v) => v is num
        ? v.toDouble()
        : (v is String ? double.tryParse(v) : null);
    final usage = TaskUsage(
      inputTokens: intOf(raw['inputTokens'] ??
          raw['totalInputTokens'] ??
          cache['inputTokens']),
      outputTokens: intOf(raw['outputTokens']),
      cacheReadTokens: intOf(cache['cacheReadTokens'] ??
          raw['cacheReadTokens'] ??
          raw['totalCacheReadTokens']),
      cacheWriteTokens: intOf(cache['cacheWriteTokens'] ??
          raw['cacheWriteTokens'] ??
          raw['totalCacheWriteTokens']),
      spentTokens: intOf(raw['spentTokens']),
      usedContext: intOf(raw['used']),
      contextSize: intOf(raw['size']),
      costAmount: doubleOf(cost?['amount'] ?? raw['costAmount']),
      costCurrency: cost?['currency']?.toString(),
      hitRate: doubleOf(cache['hitRate'] ?? raw['hitRate']),
    );
    return usage.isEmpty ? null : usage;
  }

  /// Extracts usage from a snapshot, preferring `usage` then `tokenUsage`.
  static TaskUsage? fromSnapshot(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final primary = fromJson(raw['usage'] ?? raw['tokenUsage'] ?? raw);
    if (primary != null) return primary;
    final nested = raw['snapshot'] is Map<String, dynamic>
        ? fromSnapshot(raw['snapshot'])
        : null;
    return nested;
  }

  String formatSummary({String? compactLabel}) {
    final parts = <String>[];
    final total = totalTokens;
    if (total != null) parts.add('${_compact(total)} tok');
    final cache = cacheReadTokens;
    if (cache != null && cache > 0) parts.add('cache ${_compact(cache)}');
    final used = usedContext;
    final size = contextSize;
    if (used != null && size != null && size > 0) {
      parts.add('${(used * 100 / size).round()}% ctx');
    }
    final amount = costAmount;
    if (amount != null) {
      parts.add('${amount.toStringAsFixed(amount < 1 ? 4 : 2)}'
          ' ${costCurrency ?? ''}'.trim());
    }
    return parts.isEmpty ? (compactLabel ?? '') : parts.join(' · ');
  }

  static String _compact(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1).replaceAll('.0', '')}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1).replaceAll('.0', '')}k';
    }
    return '$value';
  }

  Map<String, Object?> toJson() => {
        if (inputTokens != null) 'inputTokens': inputTokens,
        if (outputTokens != null) 'outputTokens': outputTokens,
        if (cacheReadTokens != null) 'cacheReadTokens': cacheReadTokens,
        if (cacheWriteTokens != null) 'cacheWriteTokens': cacheWriteTokens,
        if (spentTokens != null) 'spentTokens': spentTokens,
        if (usedContext != null) 'used': usedContext,
        if (contextSize != null) 'size': contextSize,
        if (costAmount != null)
          'cost': {'amount': costAmount, 'currency': costCurrency},
        if (hitRate != null) 'hitRate': hitRate,
      };

  @override
  String toString() => jsonEncode(toJson());
}
