import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../relay/ipc_codec.dart';
import '../relay/rpc_bridge.dart';
import '../relay/rpc_dictionary.dart';
import '../theme/zai_colors.dart';

/// Conversation share API (web `conversationShareService.publish` /
/// `preflight`).
///
/// The share channel is `conversation-share`. Publishing creates a public
/// read-only link for selected turns with an access mode and optional TTL.
class SharePublishResult {
  const SharePublishResult({required this.shareUrl});

  final String shareUrl;

  static SharePublishResult? fromJson(Object? raw) {
    final map = asStringKeyedMap(raw);
    final url = map?['share_url']?.toString() ?? map?['shareUrl']?.toString();
    if (url == null || url.isEmpty) return null;
    return SharePublishResult(shareUrl: url);
  }
}

class ConversationShareService {
  ConversationShareService({
    required this.bridge,
    required this.workspacePath,
    this.workspaceIdentity,
    this.sessionId,
  });

  final RpcBridge bridge;
  final String workspacePath;
  final String? workspaceIdentity;
  final String? sessionId;

  Map<String, dynamic> _scope() => {
        'workspacePath': workspacePath,
        'workspaceIdentity': ?(workspaceIdentity?.trim().isEmpty == true ? null : workspaceIdentity?.trim()),
        'sessionId': ?sessionId,
      };

  Future<Object?> preflight({List<String>? productTurnIds}) => bridge.call(
        RpcChannels.conversationShare,
        'preflight',
        {
          ..._scope(),
          if (productTurnIds != null)
            'selection': {
              'kind': 'productTurns',
              'productTurnIds': productTurnIds,
            },
        },
      );

  /// Publishes the conversation and returns the share URL (web `publish`).
  Future<SharePublishResult> publish({
    required String title,
    String accessMode = 'link',
    List<String>? productTurnIds,
    int? ttlMs,
    String? locale,
  }) async {
    final raw = await bridge.call(
      RpcChannels.conversationShare,
      'publish',
      {
        ..._scope(),
        'title': title,
        'accessMode': accessMode,
        'ttlMs': ?ttlMs,
        'locale': ?locale,
        if (productTurnIds != null)
          'selection': {
            'kind': 'productTurns',
            'productTurnIds': productTurnIds,
          },
      },
    );
    final result = SharePublishResult.fromJson(raw) ??
        SharePublishResult.fromJson(asStringKeyedMap(raw)?['result']);
    if (result == null) {
      throw StateError('Share publish did not return share_url');
    }
    return result;
  }
}

/// Bottom sheet for publishing a conversation share link.
class ConversationShareSheet extends StatefulWidget {
  const ConversationShareSheet({
    super.key,
    required this.service,
    required this.defaultTitle,
    this.productTurnIds,
  });

  final ConversationShareService service;
  final String defaultTitle;
  final List<String>? productTurnIds;

  @override
  State<ConversationShareSheet> createState() =>
      _ConversationShareSheetState();
}

class _ConversationShareSheetState extends State<ConversationShareSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.defaultTitle);
  String _accessMode = 'link';
  bool _publishing = false;
  String? _error;
  String? _url;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (_publishing) return;
    setState(() {
      _publishing = true;
      _error = null;
    });
    try {
      final result = await widget.service.publish(
        title: _title.text.trim().isEmpty
            ? widget.defaultTitle
            : _title.text.trim(),
        accessMode: _accessMode,
        productTurnIds: widget.productTurnIds,
      );
      if (!mounted) return;
      setState(() => _url = result.shareUrl);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.chatShareTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colors.foreground,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              enabled: !_publishing && _url == null,
              decoration: InputDecoration(
                labelText: l10n.chatShareTitleLabel,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _accessMode,
              decoration: InputDecoration(
                labelText: l10n.chatShareAccessLabel,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 'link',
                  child: Text(l10n.chatShareAccessLink),
                ),
                DropdownMenuItem(
                  value: 'private',
                  child: Text(l10n.chatShareAccessPrivate),
                ),
              ],
              onChanged: _publishing || _url != null
                  ? null
                  : (v) => setState(() => _accessMode = v ?? 'link'),
            ),
            if (_url != null) ...[
              const SizedBox(height: 12),
              SelectableText(
                _url!,
                style: TextStyle(fontSize: 13, color: colors.primary),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _url!));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.linkCopied)),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text(l10n.copyLink),
                  ),
                  TextButton.icon(
                    onPressed: () => SharePlus.instance.share(ShareParams(text: _url!)),
                    icon: const Icon(Icons.share_outlined, size: 16),
                    label: Text(l10n.share),
                  ),
                ],
              ),
            ] else ...[
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 12, color: colors.destructive),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _publishing ? null : _publish,
                child: _publishing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.chatSharePublish),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
