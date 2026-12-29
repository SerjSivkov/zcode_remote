import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/zcode_session.dart';
import '../screens/scan_qr_screen.dart';

/// Bottom sheet for pasting a zcode remote link. Validates and previews the
/// parsed session live before the user confirms.
class AddSessionSheet extends StatefulWidget {
  const AddSessionSheet({super.key});

  /// Shows the sheet and returns the raw link string when confirmed.
  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const AddSessionSheet(),
    );
  }

  @override
  State<AddSessionSheet> createState() => _AddSessionSheetState();
}

class _AddSessionSheetState extends State<AddSessionSheet> {
  final _controller = TextEditingController();
  ZcodeSession? _preview;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    _tryPrefillFromClipboard();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _tryPrefillFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    if (ZcodeSession.tryParse(text) == null) return;
    if (!mounted || _controller.text.isNotEmpty) return;
    _controller.text = text;
  }

  void _onChanged() {
    setState(() => _preview = ZcodeSession.tryParse(_controller.text));
  }

  Future<void> _scanQr() async {
    final link = await ScanQrScreen.scan(context);
    if (link == null || !mounted) return;
    // Fill the field so the parsed session previews before confirming.
    _controller.text = link;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final canConfirm = _preview != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.addSessionTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            l10n.addSessionDescription,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: 'https://zcode.z.ai/remote/v3?sid=…',
              border: const OutlineInputBorder(),
              suffixIcon: _controller.text.isEmpty
                  ? IconButton(
                      tooltip: l10n.pasteFromClipboardTooltip,
                      icon: const Icon(Icons.paste_rounded),
                      onPressed: () async {
                        final data =
                            await Clipboard.getData(Clipboard.kTextPlain);
                        final text = data?.text;
                        if (text != null) _controller.text = text.trim();
                      },
                    )
                  : IconButton(
                      tooltip: l10n.clearTooltip,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _controller.clear,
                    ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _scanQr,
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: Text(l10n.scanQrCode),
          ),
          const SizedBox(height: 12),
          _PreviewCard(session: _preview, hasInput: _controller.text.isNotEmpty),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: canConfirm
                ? () async {
                    final link = _controller.text.trim();
                    final l10n = AppLocalizations.of(context);
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(l10n.foreignLinkWarningTitle),
                        content: Text(l10n.foreignLinkWarningBody),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: Text(l10n.cancel),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            child: Text(l10n.foreignLinkConfirm),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !context.mounted) return;
                    // Clear clipboard so the secret link does not linger.
                    await Clipboard.setData(const ClipboardData(text: ''));
                    if (!context.mounted) return;
                    Navigator.of(context).pop(link);
                  }
                : null,
            icon: const Icon(Icons.check_rounded),
            label: Text(l10n.saveSession),
          ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.session, required this.hasInput});

  final ZcodeSession? session;
  final bool hasInput;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = session;

    if (s == null) {
      if (!hasInput) return const SizedBox.shrink();
      return Row(
        children: [
          Icon(Icons.error_outline_rounded,
              size: 18, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.invalidZcodeLink,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.computer_rounded, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.deviceName,
                    style: theme.textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis),
              ),
              if (s.appVersion.isNotEmpty)
                _Chip(label: 'v${s.appVersion}'),
            ],
          ),
          const SizedBox(height: 6),
          _kv(theme, 'sid', s.sid),
          if (s.deviceId.isNotEmpty) _kv(theme, 'device', s.deviceId),
          _kv(theme, 'token', '••••••••'),
        ],
      ),
    );
  }

  Widget _kv(ThemeData theme, String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        '$k: $v',
        style: theme.textTheme.bodySmall?.copyWith(
          fontFeatures: const [],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
