import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Ring-buffered file logger for relay/bridge diagnostics.
///
/// Never writes `hash` / `proof` — only event names, states and reason codes.
/// The log is written to the app's temporary directory and can be exported
/// from the About dialog for bug reports (web `traceRelayMessages` equivalent).
class RelayDiagnosticLog {
  RelayDiagnosticLog({this.maxEntries = 500});

  final int maxEntries;
  final List<String> _lines = [];
  Future<File>? _fileFuture;

  List<String> get lines => List.unmodifiable(_lines);

  Future<File> _resolveFile() {
    return _fileFuture ??= () async {
      final dir = await getTemporaryDirectory();
      return File('${dir.path}/zcode_remote_diagnostic.log');
    }();
  }

  void log(String event, [Map<String, Object?> fields = const {}]) {
    final safe = fields.entries
        .where((e) => !const {'hash', 'proof', 'url', 'token', 'password'}
            .contains(e.key))
        .map((e) => '${e.key}=${e.value}')
        .join(' ');
    final entry =
        '${DateTime.now().toIso8601String()} $event${safe.isEmpty ? '' : ' $safe'}';
    _lines.add(entry);
    if (_lines.length > maxEntries) {
      _lines.removeRange(0, _lines.length - maxEntries);
    }
    unawaited(_write(entry));
  }

  Future<void> _write(String entry) async {
    try {
      final file = await _resolveFile();
      await file.writeAsString('$entry\n', mode: FileMode.append);
    } catch (_) {
      // Diagnostics must never break the app.
    }
  }

  /// Returns the log file, or null if nothing has been written yet.
  Future<File?> exportFile() async {
    if (_lines.isEmpty) return null;
    try {
      return await _resolveFile();
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    _lines.clear();
    try {
      final file = await _resolveFile();
      if (file.existsSync()) await file.writeAsString('');
    } catch (_) {
      // Ignore.
    }
  }
}

final relayDiagnosticLog = RelayDiagnosticLog();
