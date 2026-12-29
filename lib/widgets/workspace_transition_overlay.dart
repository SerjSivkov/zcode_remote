import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/zai_colors.dart';

/// Transition overlay shown while a workspace bridge is being rebuilt
/// (web `b2n` `z-40` backdrop + spinner, `aria-busy`).
class WorkspaceTransitionOverlay extends StatelessWidget {
  const WorkspaceTransitionOverlay({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = ZaiColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: l10n.workspaceSwitching,
      child: Positioned.fill(
        child: Container(
          color: colors.background.withValues(alpha: 0.72),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    label ?? l10n.workspaceSwitching,
                    style: TextStyle(fontSize: 13, color: colors.foreground),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
