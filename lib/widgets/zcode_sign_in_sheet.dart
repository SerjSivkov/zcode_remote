import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../relay/zcode_auth.dart';
import '../theme/zai_colors.dart';

/// OAuth sign-in sheet for ZCode Web Remote v4.2.3 (`ws2`).
///
/// Starts the same device-style CLI OAuth flow used by the web client and
/// polls until the user authorizes in the system browser, then stores the
/// ZCode JWT in secure storage.
class ZcodeSignInSheet extends StatefulWidget {
  const ZcodeSignInSheet({super.key, this.authService, this.host = 'zcode.z.ai'});

  final ZcodeAuthService? authService;
  final String host;

  static Future<ZcodeAuthSession?> show(
    BuildContext context, {
    ZcodeAuthService? authService,
    String host = 'zcode.z.ai',
  }) {
    return showDialog<ZcodeAuthSession>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ZcodeSignInSheet(authService: authService, host: host),
    );
  }

  @override
  State<ZcodeSignInSheet> createState() => _ZcodeSignInSheetState();
}

class _ZcodeSignInSheetState extends State<ZcodeSignInSheet> {
  late final ZcodeAuthService _auth = widget.authService ?? ZcodeAuthService();
  String? _status;
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
      _status = 'Starting sign-in…';
    });
    try {
      final flow = await _auth.startLogin(widget.host);
      final url = Uri.parse(flow.authorizeUrl);
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw const ZcodeAuthException('browser-unavailable', 'Could not open browser');
      }
      if (!mounted) return;
      setState(() => _status = 'Waiting for authorization in the browser…');
      final session = await _auth.waitForLogin(
        host: widget.host,
        flowId: flow.flowId,
        pollToken: flow.pollToken,
      );
      debugPrint('[oauth] sheet got session');
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(session);
      }
    } on ZcodeAuthException catch (e) {
      debugPrint('[oauth] sheet error: ${e.reason} ${e.message}');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message.isNotEmpty ? e.message : e.reason;
      });
    } catch (e) {
      debugPrint('[oauth] sheet exception: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.zcodeSignInTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.zcodeSignInBody,
              style: TextStyle(fontSize: 13, color: colors.foregroundSubtle),
            ),
            const SizedBox(height: 16),
            if (_busy) ...[
              Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _status ?? '',
                      style: TextStyle(fontSize: 13, color: colors.foreground),
                    ),
                  ),
                ],
              ),
            ] else
              Text(
                _error ?? '',
                style: TextStyle(fontSize: 13, color: colors.destructive),
              ),
          ],
        ),
      ),
      actions: [
        if (!_busy)
          TextButton(
            onPressed: () => unawaited(_start()),
            child: Text(l10n.reconnect),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}
