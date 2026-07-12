import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../utils/markdown.dart';
import '../utils/update_checker.dart';

/// Dialog shown when a newer GitHub release is available.
class UpdateDialog extends StatelessWidget {
  const UpdateDialog({super.key, required this.update});

  final UpdateInfo update;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l10n.updateAvailableTitle(update.version)),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.whatsNew, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            MarkdownText(
              update.body,
              baseStyle: theme.textTheme.bodySmall,
              color: theme.colorScheme.onSurface,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.later),
        ),
        FilledButton.icon(
          onPressed: () async {
            final uri = Uri.parse(update.url);
            if (await canLaunchUrl(uri)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          },
          icon: const Icon(Icons.open_in_new_rounded),
          label: Text(l10n.openRelease),
        ),
      ],
    );
  }
}
