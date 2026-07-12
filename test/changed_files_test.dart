import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/models/chat_message.dart';

void main() {
  // Snapshot tool shape: {type:'tool', callId, tool, state:{status, input, output}}.
  Map<String, dynamic> editMsg(List<Map<String, dynamic>> tools) => {
        'info': {'messageId': 'm', 'role': 'assistant'},
        'parts': [
          for (final t in tools)
            {
              'type': 'tool',
              'callId': t['callId'],
              'tool': t['tool'] ?? 'Edit',
              'state': {
                'status': 'completed',
                'input': t['input'],
              },
            },
        ],
      };

  group('ChatMessage.changedFiles', () {
    test('aggregates one entry per file with summed counts', () {
      final msg = parseSnapshotMessages({
        'messages': [
          editMsg([
            {
              'callId': 'c1',
              'input': {
                'file_path': '/lib/a.dart',
                'old_string': 'x',
                'new_string': 'y',
              },
            },
            {
              'callId': 'c2',
              'input': {
                'file_path': '/lib/a.dart',
                'old_string': 'p\nq',
                'new_string': 'P\nQ',
              },
            },
            {
              'callId': 'c3',
              'input': {
                'file_path': '/lib/b.dart',
                'old_string': 'm',
                'new_string': 'n',
              },
            },
          ]),
        ],
      }).single;

      final changed = msg.changedFiles;
      expect(changed, hasLength(2)); // a.dart merged, b.dart separate
      final a = changed.firstWhere((f) => f.path == '/lib/a.dart');
      expect(a.diffs, hasLength(2));
      expect(a.added, 3); // 1 + 2
      expect(a.removed, 3);
      expect(a.fileName, 'a.dart');
      expect(a.directory, '/lib/');
    });

    test('ignores non-edit tools without diffs', () {
      final msg = parseSnapshotMessages({
        'messages': [
          {
            'info': {'messageId': 'm', 'role': 'assistant'},
            'parts': [
              {
                'type': 'tool',
                'callId': 'c1',
                'tool': 'Bash',
                'state': {
                  'status': 'completed',
                  'input': {'command': 'ls'},
                  'output': 'total 0',
                },
              },
            ],
          },
        ],
      }).single;
      expect(msg.changedFiles, isEmpty);
    });

    test('empty for messages with no tools', () {
      final msg = parseSnapshotMessages({
        'messages': [
          {
            'info': {'messageId': 'm', 'role': 'assistant'},
            'parts': [
              {'type': 'text', 'text': 'hello'},
            ],
          },
        ],
      }).single;
      expect(msg.changedFiles, isEmpty);
    });
  });
}
