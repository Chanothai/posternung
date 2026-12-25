import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/theme/app_theme.dart';
import 'package:posternung/features/terms/presentation/screens/terms_screen.dart';
import 'package:posternung/features/terms/presentation/terms_content.dart';

// Fixture text for the page tests ONLY. It is not the terms of sale and must
// never be copied into `terms_content.dart` (ADR-0038 D5).
const List<TermsSection> _fixture = <TermsSection>[
  TermsSection(
    heading: 'FIXTURE-HEAD-1',
    body: ['FIXTURE-BODY-1a', 'FIXTURE-BODY-1b'],
  ),
  TermsSection(heading: 'FIXTURE-HEAD-2', body: ['FIXTURE-BODY-2']),
];

Widget _harness({
  String version = 'fixture-v7',
  List<TermsSection> sections = _fixture,
  bool useDefaults = false,
}) => MaterialApp.router(
  // The real theme, as `main.dart` installs it.
  theme: AppTheme.dark(),
  routerConfig: GoRouter(
    initialLocation: AppRoutes.termsPath,
    routes: [
      GoRoute(
        path: AppRoutes.termsPath,
        builder: (_, _) => useDefaults
            ? const TermsScreen()
            : TermsScreen(version: version, sections: sections),
      ),
      GoRoute(
        path: AppRoutes.homePath,
        builder: (_, _) => const Text('HOME_STUB'),
      ),
    ],
  ),
);

void main() {
  testWidgets('shows the Closed Beta badge, the title, the version and every '
      'heading and paragraph of the supplied text', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    expect(find.text('ฉบับทดลอง Closed Beta'), findsOneWidget);
    expect(find.text('เงื่อนไขการซื้อขาย'), findsOneWidget);
    expect(find.text('ฉบับที่ fixture-v7'), findsOneWidget);
    for (final t in [
      'FIXTURE-HEAD-1',
      'FIXTURE-BODY-1a',
      'FIXTURE-BODY-1b',
      'FIXTURE-HEAD-2',
      'FIXTURE-BODY-2',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });

  testWidgets('closed world: only the badge, title, version line and the '
      'supplied text are on the page — no consent box, no extra wording', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .toSet();
    expect(texts, {
      AppStrings.termsBetaBadge,
      AppStrings.termsPageTitle,
      '${AppStrings.termsVersionLabelPrefix}fixture-v7',
      'FIXTURE-HEAD-1',
      'FIXTURE-BODY-1a',
      'FIXTURE-BODY-1b',
      'FIXTURE-HEAD-2',
      'FIXTURE-BODY-2',
    });
    // Acceptance happens on /checkout; this page has no control of its own.
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
  });

  testWidgets('the default constructor shows kTermsVersion from '
      'terms_content.dart — the number the order carries', (tester) async {
    await tester.pumpWidget(_harness(useDefaults: true));
    await tester.pump();

    expect(
      find.text('${AppStrings.termsVersionLabelPrefix}$kTermsVersion'),
      findsOneWidget,
    );
    expect(find.text('ฉบับทดลอง Closed Beta'), findsOneWidget);
  });

  testWidgets('an empty body still shows the badge and version (the page '
      'does not invent text to fill it)', (tester) async {
    await tester.pumpWidget(_harness(sections: const []));
    await tester.pump();

    expect(find.text('ฉบับทดลอง Closed Beta'), findsOneWidget);
    expect(find.text('ฉบับที่ fixture-v7'), findsOneWidget);
    expect(tester.widgetList<Text>(find.byType(Text)), hasLength(3));
  });

  testWidgets('320 wide at 2.0x text under the real theme: nothing overflows '
      'and everything can be scrolled to', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(_harness());
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('FIXTURE-BODY-2'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('FIXTURE-BODY-2'), findsOneWidget);
  });

  testWidgets('opened as the first route (nothing to pop), back goes home '
      'instead of throwing', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('HOME_STUB'), findsOneWidget);
  });
}
