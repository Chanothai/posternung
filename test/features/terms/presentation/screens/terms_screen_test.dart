import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posternung/core/router/app_router.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/theme/app_theme.dart';
import 'package:posternung/features/terms/presentation/screens/terms_screen.dart';
import 'package:posternung/features/terms/presentation/providers/terms_providers.dart';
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

/// The **real** route table (`appRoutes`), not a stand-in route that builds
/// `TermsScreen` itself — so what is checked is what the app does when
/// `/terms` is opened. The document comes from `termsDocumentProvider`, the
/// provider `termsVersionProvider` (the order's `terms_version`) also reads.
Widget _harness({
  TermsDocument document = const TermsDocument(
    version: 'fixture-v7',
    sections: _fixture,
  ),
  bool useDefaults = false,
}) => ProviderScope(
  overrides: [
    if (!useDefaults) termsDocumentProvider.overrideWithValue(document),
  ],
  child: MaterialApp.router(
    // The real theme, as `main.dart` installs it.
    theme: AppTheme.dark(),
    routerConfig: GoRouter(
      initialLocation: AppRoutes.termsPath,
      routes: [...appRoutes],
    ),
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
    await tester.pumpWidget(
      _harness(
        document: const TermsDocument(version: 'fixture-v7', sections: []),
      ),
    );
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

  testWidgets('the REAL beta-1 text at 320 wide and 2.0x: nothing overflows, '
      'every heading and paragraph can be scrolled to and is painted', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(_harness(useDefaults: true));
    await tester.pump();
    expect(kTermsSections, hasLength(7));

    for (final section in kTermsSections) {
      for (final text in [section.heading, ...section.body]) {
        await tester.scrollUntilVisible(
          find.text(text),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(text), findsOneWidget, reason: text);
        final box = tester.renderObject<RenderBox>(find.text(text));
        final right = box.localToGlobal(Offset(box.size.width, 0)).dx;
        expect(right, lessThanOrEqualTo(320.0), reason: 'clipped: $text');
        expect(tester.takeException(), isNull, reason: text);
      }
    }
  });

  testWidgets('opened as the first route (nothing to pop), back goes home '
      'instead of throwing', (tester) async {
    // The real home route needs the whole auth stack; a stub home is enough
    // to see where back goes.
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: AppTheme.dark(),
          routerConfig: GoRouter(
            initialLocation: AppRoutes.termsPath,
            routes: [
              GoRoute(
                path: AppRoutes.termsPath,
                builder: (_, _) => const TermsScreen(),
              ),
              GoRoute(
                path: AppRoutes.homePath,
                builder: (_, _) => const Text('HOME_STUB'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('HOME_STUB'), findsOneWidget);
  });

  testWidgets('text contrast guideline holds on the real /terms route, badge '
      'included (textPrimary on the soft red wash, not red text)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_harness());
    await tester.pump();

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('route wiring: the version and every heading and paragraph on '
      '/terms are the ones in termsDocumentProvider — nothing is taken from '
      'constants or constructor arguments', (tester) async {
    const other = TermsDocument(
      version: 'other-v9',
      sections: [
        TermsSection(heading: 'OTHER-H', body: ['OTHER-P1', 'OTHER-P2']),
      ],
    );
    await tester.pumpWidget(_harness(document: other));
    await tester.pump();

    expect(find.text('ฉบับที่ other-v9'), findsOneWidget);
    for (final t in ['OTHER-H', 'OTHER-P1', 'OTHER-P2']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text('FIXTURE-HEAD-1'), findsNothing);
    expect(find.text('ฉบับที่ $kTermsVersion'), findsNothing);
  });

  test('the provider default is the shipped version with the shipped text — '
      'the same objects terms_content.dart declares', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final doc = container.read(termsDocumentProvider);
    expect(doc.version, kTermsVersion);
    expect(identical(doc.sections, kTermsSections), isTrue);
  });
}
