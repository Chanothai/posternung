import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/theme/app_theme.dart';
import 'package:posternung/features/checkout/presentation/widgets/checkout_order_summary.dart';
import 'package:posternung/features/poster/domain/entities/poster_detail.dart';
import 'package:posternung/features/poster/domain/entities/poster_status.dart';

PosterDetail _poster({String title = 'Blade Runner'}) => PosterDetail(
  id: 'p1',
  title: title,
  price: '450.00',
  status: PosterStatus.available,
  conditionGrade: null,
  eraDecade: 1980,
  studio: 'Warner Bros',
  primaryImageUrl: null,
  tmdbId: null,
  size: null,
  description: null,
  isAuthenticated: true,
  authenticityNote: null,
  provenance: null,
  images: const [],
  createdAt: DateTime(2024),
  posterType: null,
  releaseRegion: null,
  releaseDateText: null,
  releaseDate: null,
  copyrightYear: null,
  sizeFormat: null,
  year: null,
  restorationStatus: null,
  restorationNote: null,
);

void main() {
  // Found while building SCR-08 slice T: at a 320-wide screen with the
  // system font at 2.0x, the label/value rows overflowed horizontally. The
  // test runs under the app's real theme at exactly that size.
  testWidgets('does not overflow at 320 wide with text scale 2.0, and still '
      'shows every row', (tester) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: CheckoutOrderSummary(
              poster: _poster(title: 'Blade Runner (1982) Original Poster'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('฿450.00'), findsOneWidget);
    expect(find.text('ราคาสินค้า'), findsOneWidget);
    expect(find.text('ค่าจัดส่ง'), findsOneWidget);
    expect(find.text('฿0'), findsOneWidget);
  });
}
