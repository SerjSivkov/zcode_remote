import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/conversation_share.dart';
import 'package:zcode_remote/relay/rpc_bridge.dart';

void main() {
  test('SharePublishResult.fromJson parses share_url', () {
    final result = SharePublishResult.fromJson({'share_url': 'https://zcode.z.ai/share/abc'});
    expect(result?.shareUrl, 'https://zcode.z.ai/share/abc');
    expect(SharePublishResult.fromJson({'status': 'failed'}), isNull);
  });

  test('publish sends scope, title, accessMode and selection', () async {
    final calls = <String, Map<String, dynamic>>{};
    final service = ConversationShareService(
      bridge: _Bridge(calls),
      workspacePath: '/ws',
      workspaceIdentity: 'ws-1',
      sessionId: 'sess_1',
    );
    final result = await service.publish(
      title: 'Bug fix',
      accessMode: 'private',
      productTurnIds: ['t1', 't2'],
      ttlMs: 3600000,
    );
    expect(result.shareUrl, contains('/share/'));
    final publish = calls['publish']!;
    expect(publish['workspacePath'], '/ws');
    expect(publish['workspaceIdentity'], 'ws-1');
    expect(publish['sessionId'], 'sess_1');
    expect(publish['title'], 'Bug fix');
    expect(publish['accessMode'], 'private');
    expect(publish['ttlMs'], 3600000);
    expect(publish['selection'], {
      'kind': 'productTurns',
      'productTurnIds': ['t1', 't2'],
    });
  });
}

class _Bridge extends RpcBridge {
  _Bridge(this.calls)
      : super(
          workspaceKey: '/ws',
          openBridgeGeneration: 1,
          sendPayload: (_) {},
        );

  final Map<String, Map<String, dynamic>> calls;

  @override
  Future<Object?> call(String channel, String method, [Object? arg]) async {
    calls[method] = Map<String, dynamic>.from(arg as Map);
    return {'share_url': 'https://zcode.z.ai/share/abc'};
  }
}
