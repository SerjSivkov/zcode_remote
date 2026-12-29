import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zcode_remote/l10n/app_localizations.dart';
import 'package:zcode_remote/models/zcode_session.dart';
import 'package:zcode_remote/theme/theme_controller.dart';
import 'package:zcode_remote/theme/zai_colors.dart';
import 'package:zcode_remote/widgets/session_card.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ZaiColors.lightTheme(),
      home: Scaffold(body: child),
    );
  }

  testWidgets('SessionCard renders device name, sid and opens Live', (tester) async {
    final session = ZcodeSession.tryParse(
      'https://zcode.z.ai/remote/v4?sid=d_ABC123456&mid=dev1&name=MacBookPro&app_version=4.2.1',
    )!;
    var liveTapped = false;
    await tester.pumpWidget(
      wrap(
        SessionCard(
          session: session,
          onOpen: () {},
          onLive: () => liveTapped = true,
          onRename: () {},
          onCopy: () {},
          onShare: () {},
          onDelete: () {},
        ),
      ),
    );
    expect(find.text('MacBookPro'), findsOneWidget);
    expect(find.textContaining('v4.2.1'), findsOneWidget);
    await tester.tap(find.text('MacBookPro'));
    await tester.pumpAndSettle();
    expect(liveTapped, isTrue);
  });

  testWidgets('SessionCard overflow menu exposes archive and delete', (tester) async {
    final session = ZcodeSession.tryParse(
      'https://zcode.z.ai/remote/v4?sid=d_ABC123456&mid=dev1&name=MacBookPro',
    )!;
    await tester.pumpWidget(
      wrap(
        SessionCard(
          session: session,
          onOpen: () {},
          onLive: () {},
          onRename: () {},
          onCopy: () {},
          onShare: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.tap(find.byTooltip('Session actions'));
    await tester.pumpAndSettle();
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('ThemeController persists preference', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = ThemeController.create(prefs);
    expect(controller.preference, ThemePreference.dark);
    await controller.setPreference(ThemePreference.light);
    expect(
      ThemeController.create(prefs).preference,
      ThemePreference.light,
    );
  });
}
