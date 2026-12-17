import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posternung/core/router/app_routes.dart';
import 'package:posternung/core/strings/app_strings.dart';
import 'package:posternung/core/theme/app_theme.dart';
import 'package:posternung/features/privacy/presentation/screens/privacy_screen.dart';

/// Every `Text.data` on the page, closed-world (test-quality §4) — the
/// allowlist is built entirely from `AppStrings` constants, never copied
/// from what the screen renders today.
Set<String> _allTexts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data)
    .whereType<String>()
    .toSet();

/// ADR-0020 D11 as Amendment 5 (A5-D1) says it must ship: the D11 block
/// **minus** the TikTok and Omise lines, nothing reworded. Copied
/// character for character from the ADR — NOT built from `AppStrings`, which
/// would only prove the screen equals itself (a "30 วัน" -> "60 วัน" edit in
/// `AppStrings` would pass). Editing any line here needs the owner's
/// approval first; the wording has a legal dimension.
const List<String> _adr0020D11MinusTwoLines = <String>[
  // heading + controller
  'ข้อมูลส่วนตัวของคุณ',
  'ผู้เก็บและดูแลข้อมูลนี้คือ FrameShine โดย ชโนทัย ดวงระหว้า',
  // เราเก็บอะไร
  'เราเก็บอะไร',
  'เบอร์โทรหรืออีเมลที่คุณใช้เข้าสู่ระบบ · ชื่อผู้รับ ที่อยู่ และเบอร์โทรที่คุณกรอกตอนสั่งซื้อ',
  'เราไม่เก็บเลขบัตรประชาชน และไม่เก็บข้อมูลบัตรเครดิต',
  // เก็บไปทำอะไร
  'เก็บไปทำอะไร',
  'เพื่อส่งของให้ถึงคุณ ออกใบเสร็จ และติดต่อกลับเมื่อมีปัญหาเรื่องคำสั่งซื้อ',
  'เราเก็บเท่าที่จำเป็นต่อการซื้อขาย จึงไม่ได้ขอความยินยอมแยกอีกชั้น',
  // ส่งให้ใครบ้าง (TikTok and Omise lines removed by A5-D1)
  'ส่งให้ใครบ้าง',
  '‣ Firebase ของ Google — เบอร์โทรหรืออีเมล เพื่อยืนยันตัวตนตอนเข้าสู่ระบบ',
  '‣ Google Drive — ไฟล์ใบเสร็จที่มีชื่อคุณ ถูกสำรองไว้ในบัญชีของร้าน (ไม่มีที่อยู่ในใบเสร็จ)',
  'เราไม่ขายข้อมูลของคุณให้ใคร',
  // เก็บนานแค่ไหน
  'เก็บนานแค่ไหน',
  '‣ ที่อยู่และเบอร์ที่ใช้จัดส่ง — ลบออกจากระบบภายใน 90 วันหลังเรายืนยันว่าส่งถึงแล้ว',
  '‣ ใบเสร็จและเอกสารการเงินที่มีชื่อคุณ — เก็บ 5 ปี ตามภาระทางบัญชีและภาษี ช่วงเวลานี้เราลบให้ไม่ได้แม้คุณจะขอ',
  '‣ เบอร์/อีเมลที่ใช้เข้าสู่ระบบ — เก็บไว้ตราบที่บัญชีของคุณยังอยู่',
  // อยากดูหรืออยากให้ลบ ติดต่อที่ไหน
  'อยากดูหรืออยากให้ลบ ติดต่อที่ไหน',
  'ทักมาที่ LINE @frameshine บอกเบอร์หรืออีเมลที่ใช้สั่งซื้อ',
  'เราจะตอบกลับภายใน 30 วัน นับจากวันที่ได้รับคำขอ',
  'ส่วนที่ลบไม่ได้ในช่วงนี้คือใบเสร็จและเอกสารการเงินตามที่บอกไว้ข้างบน',
];

/// A5-D2: the draft label is part of the page.
const String _adr0020DraftBadge = 'ฉบับร่าง — อยู่ระหว่างตรวจสอบ';

Widget _harness() => MaterialApp.router(
  theme: AppTheme.dark(),
  routerConfig: GoRouter(
    initialLocation: '/',
    routes: [GoRoute(path: '/', builder: (_, _) => const PrivacyScreen())],
  ),
);

/// The privacy notice is long enough that the default 800x600 test surface
/// only renders the first few sections — a `ListView`'s `Sliver` only
/// builds/lays out what's within the viewport + cache extent, list-view or
/// builder-backed alike. A tall, narrow surface (same trick used in
/// `poster_details_accordion_test.dart`) fits the whole page without
/// needing to scroll, so `find.text()` can see every section at once.
Future<void> _useTallSurface(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('shows the draft badge on the page itself (A5-D2), not only '
      'in a source comment', (tester) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(_harness());

    expect(find.text(AppStrings.privacyDraftBadge), findsOneWidget);
  });

  testWidgets('draft badge reads "อยู่ระหว่างตรวจสอบ" and never "รอเจ้าของ" '
      '(SCR-09 AC-9: wording a user sees must not name the owner)', (
    tester,
  ) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(_harness());

    expect(find.text(_adr0020DraftBadge), findsOneWidget);
    expect(find.textContaining('รอเจ้าของ'), findsNothing);
  });

  testWidgets('renders every D11-minus-two-lines line verbatim — compared '
      'with the ADR\'s own text, not with AppStrings', (tester) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(_harness());

    expect(_adr0020D11MinusTwoLines.length, 20);
    for (final expected in _adr0020D11MinusTwoLines) {
      expect(find.text(expected), findsOneWidget, reason: 'missing: $expected');
    }
  });

  testWidgets(
    'never mentions TikTok or Omise — both were removed from D11 because '
    'ADR-0029 made them false (Amendment 5 A5-D1)',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(_harness());

      final texts = _allTexts(tester);
      expect(texts.where((t) => t.contains('TikTok')), isEmpty);
      expect(texts.where((t) => t.contains('Omise')), isEmpty);
    },
  );

  testWidgets(
    'never uses the forbidden words "รับรอง"/"การันตี" (D11, carried over '
    'unchanged by Amendment 5)',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(_harness());

      final texts = _allTexts(tester);
      expect(texts.where((t) => t.contains('รับรอง')), isEmpty);
      expect(texts.where((t) => t.contains('การันตี')), isEmpty);
    },
  );

  testWidgets('mentions the LINE contact channel (@frameshine)', (
    tester,
  ) async {
    await _useTallSurface(tester);
    await tester.pumpWidget(_harness());

    expect(find.textContaining('@frameshine'), findsOneWidget);
  });

  testWidgets(
    'closed-world: every Text on the page is one of the ADR-0020 D11 lines '
    '(minus the two) or the draft badge — nothing else, nothing missing',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(_harness());

      // Built from the ADR literals, not from `AppStrings`.
      final allowlist = <String>{
        _adr0020DraftBadge,
        ..._adr0020D11MinusTwoLines,
      };

      final texts = _allTexts(tester);
      expect(texts.difference(allowlist), isEmpty);
      expect(allowlist.difference(texts), isEmpty);
    },
  );

  testWidgets(
    'F9 — opened as the initial route (no back stack), tapping back goes '
    'home instead of throwing GoError(\'There is nothing to pop\')',
    (tester) async {
      await _useTallSurface(tester);
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: AppRoutes.privacyPath,
            routes: [
              GoRoute(
                path: AppRoutes.privacyPath,
                builder: (_, _) => const PrivacyScreen(),
              ),
              GoRoute(
                path: AppRoutes.homePath,
                builder: (_, _) => const Text('HOME_STUB'),
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('HOME_STUB'), findsOneWidget);
    },
  );
}
