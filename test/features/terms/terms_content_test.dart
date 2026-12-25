import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/features/terms/presentation/terms_content.dart';

/// What is wrong with [sections] as the text of the terms of sale
/// (`ADR-0038` D5, `ADR-0035` A5-D3). Empty list = nothing wrong. Kept as a
/// plain function so the guard itself is tested against known-bad fixtures
/// below — a guard that has never been shown to fail is not a guard.
List<String> termsContentProblems(List<TermsSection> sections) {
  final problems = <String>[];
  if (sections.isEmpty) {
    problems.add('no sections — the owner has not supplied the terms yet');
  }
  const sampleMarkers = <String>[
    'lorem',
    'ipsum',
    'todo',
    'tbd',
    'placeholder',
    'sample',
    'dummy',
    'xxx',
    'ตัวอย่าง',
    'ข้อความทดสอบ',
    'รอเจ้าของ',
  ];
  for (final section in sections) {
    final texts = <String>[section.heading, ...section.body];
    if (section.heading.trim().isEmpty) problems.add('blank heading');
    if (section.body.isEmpty || section.body.every((t) => t.trim().isEmpty)) {
      problems.add('section "${section.heading}" has no body');
    }
    for (final text in texts) {
      final lower = text.toLowerCase();
      for (final marker in sampleMarkers) {
        if (lower.contains(marker)) {
          problems.add('"$text" contains sample-text marker "$marker"');
        }
      }
    }
  }
  return problems;
}

void main() {
  // 🔴 THIS TEST IS RED ON PURPOSE until the owner delivers the terms text
  // (ADR-0038 D5 · ADR-0035 A5-D3). Do not skip it, loosen it, or put
  // sample text in `terms_content.dart` to turn it green: the app must not
  // ship an empty or invented set of terms. It goes green by pasting the
  // owner-approved wording into `kTermsSections` and bumping `kTermsVersion`.
  test('the terms body is not empty and contains no sample text '
      '(red until the owner supplies it)', () {
    expect(termsContentProblems(kTermsSections), isEmpty);
  });

  group('the guard above really rejects what it exists to reject', () {
    test('empty list', () {
      expect(termsContentProblems(const []), isNotEmpty);
    });

    test('lorem ipsum, a TODO and Thai "ตัวอย่าง" are each caught', () {
      for (final bad in [
        'Lorem ipsum dolor',
        'TODO: write terms',
        'ตัวอย่าง',
      ]) {
        expect(
          termsContentProblems([
            TermsSection(heading: 'หัวข้อ', body: [bad]),
          ]),
          isNotEmpty,
          reason: bad,
        );
      }
    });

    test('a blank heading and a section with no body are caught', () {
      expect(
        termsContentProblems(const [
          TermsSection(heading: ' ', body: ['ข้อความ']),
        ]),
        isNotEmpty,
      );
      expect(
        termsContentProblems(const [TermsSection(heading: 'หัวข้อ', body: [])]),
        isNotEmpty,
      );
    });

    test('ordinary approved-looking text passes', () {
      expect(
        termsContentProblems(const [
          TermsSection(heading: 'การชำระเงิน', body: ['โอนตามยอดที่แจ้ง']),
        ]),
        isEmpty,
      );
    });
  });

  group('the version', () {
    test('fits the contract (1..32 characters) and is not blank', () {
      expect(kTermsVersion.trim(), isNotEmpty);
      expect(kTermsVersion.length, inInclusiveRange(1, 32));
    });

    test('its value is spelled in exactly one place under lib/ — '
        'terms_content.dart — so the text and the version change together', () {
      final needle = RegExp("['\"]${RegExp.escape(kTermsVersion)}['\"]");
      final offenders = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .where((f) => !f.path.endsWith('terms_content.dart'))
          .where((f) => needle.hasMatch(f.readAsStringSync()))
          .map((f) => f.path)
          .toList();
      expect(offenders, isEmpty);
    });
  });
}
