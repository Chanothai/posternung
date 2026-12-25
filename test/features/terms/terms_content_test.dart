import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/features/terms/presentation/terms_content.dart';

/// version -> SHA-256 (lower-case hex) of [canonicalTermsText] for the text the
/// **owner approved** under that version (`ADR-0038` D4/D5, `ADR-0035` A5-D3).
///
/// 🔴 A digest goes in here **only when the owner has approved that exact
/// text**, and it is added in the same commit that pastes the text into
/// `terms_content.dart` and sets `kTermsVersion`. 🔴 **Never edit the digest of
/// a version that has shipped** — a text change is a *new* version: add a new
/// key, bump `kTermsVersion`, release the app, and only then change the
/// server's config (`ADR-0038` Consequences).
///
/// `beta-1` has no digest on purpose: the owner has not delivered the text yet,
/// so [the test below] is red and says why. No package is added for this —
/// SHA-256 is implemented in this file ([sha256Hex]) and checked against the
/// published test vectors.
const Map<String, String> _approvedDigests = <String, String>{};

/// The exact text, unambiguously serialised: a JSON array of
/// `{heading, body[]}` so a moved paragraph, a merged section or one changed
/// character all change the bytes.
String canonicalTermsText(List<TermsSection> sections) => jsonEncode([
  for (final s in sections) {'heading': s.heading, 'body': s.body},
]);

// ---- SHA-256 (FIPS 180-4), pure Dart ------------------------------------

const List<int> _k = <int>[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, //
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

String sha256Hex(List<int> message) {
  const m = 0xffffffff;
  int rotr(int x, int n) => ((x >>> n) | (x << (32 - n))) & m;
  final h = <int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, //
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ];
  final bytes = <int>[...message, 0x80];
  while (bytes.length % 64 != 56) {
    bytes.add(0);
  }
  final bitLength = message.length * 8;
  for (var i = 7; i >= 0; i--) {
    bytes.add((bitLength >> (8 * i)) & 0xff);
  }
  final w = List<int>.filled(64, 0);
  for (var off = 0; off < bytes.length; off += 64) {
    for (var t = 0; t < 16; t++) {
      w[t] =
          (bytes[off + 4 * t] << 24) |
          (bytes[off + 4 * t + 1] << 16) |
          (bytes[off + 4 * t + 2] << 8) |
          bytes[off + 4 * t + 3];
    }
    for (var t = 16; t < 64; t++) {
      final s0 = rotr(w[t - 15], 7) ^ rotr(w[t - 15], 18) ^ (w[t - 15] >>> 3);
      final s1 = rotr(w[t - 2], 17) ^ rotr(w[t - 2], 19) ^ (w[t - 2] >>> 10);
      w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & m;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3];
    var e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var t = 0; t < 64; t++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & m) & g);
      final t1 = (hh + s1 + ch + _k[t] + w[t]) & m;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & m;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & m;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & m;
    }
    h[0] = (h[0] + a) & m;
    h[1] = (h[1] + b) & m;
    h[2] = (h[2] + c) & m;
    h[3] = (h[3] + d) & m;
    h[4] = (h[4] + e) & m;
    h[5] = (h[5] + f) & m;
    h[6] = (h[6] + g) & m;
    h[7] = (h[7] + hh) & m;
  }
  return h.map((x) => x.toRadixString(16).padLeft(8, '0')).join();
}

String termsDigest(List<TermsSection> sections) =>
    sha256Hex(utf8.encode(canonicalTermsText(sections)));

/// Whitespace and zero-width characters removed — what is left of a heading or
/// paragraph that "looks empty".
String _visible(String s) =>
    s.replaceAll(RegExp(r'[\s\u200b-\u200d\u2060\ufeff]'), '');

/// What is wrong with [sections] as the text of [version]. Empty = nothing.
/// A plain function so the guard itself is proved on fixtures below.
List<String> termsContentProblems(
  String version,
  List<TermsSection> sections,
  Map<String, String> approvedDigests,
) {
  final problems = <String>[];
  if (sections.isEmpty) {
    problems.add('no sections — the owner has not supplied the terms yet');
  }
  for (final s in sections) {
    if (_visible(s.heading).isEmpty) problems.add('a heading is blank');
    if (s.body.isEmpty || s.body.every((p) => _visible(p).isEmpty)) {
      problems.add('section "${s.heading}" has no visible body');
    }
    if (s.body.any((p) => _visible(p).isEmpty)) {
      problems.add('section "${s.heading}" has a blank paragraph');
    }
  }
  final approved = approvedDigests[version];
  final actual = termsDigest(sections);
  if (approved == null) {
    problems.add(
      'version "$version" has no owner-approved digest. Digest of the '
      'current text: $actual — add it to _approvedDigests only once the owner '
      'has approved exactly this text',
    );
  } else if (approved != actual) {
    problems.add(
      'the text no longer matches the digest approved for "$version" '
      '(approved $approved, now $actual). A change to the text needs a NEW '
      'version, never an edit of a released one',
    );
  }
  return problems;
}

void main() {
  // 🔴 RED ON PURPOSE until the owner delivers the terms (ADR-0038 D5 ·
  // ADR-0035 A5-D3). It goes green only when the owner-approved text is in
  // `kTermsSections` AND its digest is in `_approvedDigests` under the current
  // `kTermsVersion`. Never skip or loosen it.
  test('the terms body is non-empty and is exactly the text the owner approved '
      'for kTermsVersion (red until the owner supplies it)', () {
    expect(
      termsContentProblems(kTermsVersion, kTermsSections, _approvedDigests),
      isEmpty,
    );
  });

  group('SHA-256 helper against the published vectors', () {
    test('empty, "abc" and the 448-bit message', () {
      expect(
        sha256Hex(const []),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        sha256Hex(
          utf8.encode(
            'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
          ),
        ),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });

    test('a message that crosses a block boundary (one million "a")', () {
      expect(
        sha256Hex(List<int>.filled(1000000, 0x61)),
        'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
      );
    });
  });

  group('the guard rejects what it exists to reject (fixtures)', () {
    const text = <TermsSection>[
      TermsSection(
        heading: 'การชำระเงิน',
        body: ['โอนตามยอดที่แจ้ง', 'ข้อสอง'],
      ),
    ];
    final approved = <String, String>{'fx-1': termsDigest(text)};

    test('the approved text under its version passes', () {
      expect(termsContentProblems('fx-1', text, approved), isEmpty);
    });

    test('ONE changed character in a paragraph is caught', () {
      const edited = <TermsSection>[
        TermsSection(
          heading: 'การชำระเงิน',
          body: ['โอนตามยอดที่แจ้ง', 'ข้อสาม'],
        ),
      ];
      expect(termsContentProblems('fx-1', edited, approved), isNotEmpty);
    });

    test('one changed character in a heading, a reordered paragraph and an '
        'added paragraph are each caught', () {
      for (final edited in <List<TermsSection>>[
        const [
          TermsSection(
            heading: 'การชำระเงิ',
            body: ['โอนตามยอดที่แจ้ง', 'ข้อสอง'],
          ),
        ],
        const [
          TermsSection(
            heading: 'การชำระเงิน',
            body: ['ข้อสอง', 'โอนตามยอดที่แจ้ง'],
          ),
        ],
        const [
          TermsSection(
            heading: 'การชำระเงิน',
            body: ['โอนตามยอดที่แจ้ง', 'ข้อสอง', 'ข้อสาม'],
          ),
        ],
      ]) {
        expect(termsContentProblems('fx-1', edited, approved), isNotEmpty);
      }
    });

    test('text under a version with no approved digest is caught, and the '
        'message says what to do', () {
      final problems = termsContentProblems('fx-2', text, approved);
      expect(problems.single, contains('no owner-approved digest'));
      expect(problems.single, contains(termsDigest(text)));
    });

    test('empty text, a blank heading, a zero-width-only paragraph and a '
        'section with no body are caught even if a digest were recorded', () {
      for (final bad in <List<TermsSection>>[
        const [],
        const [
          TermsSection(heading: ' \u200b ', body: ['ข้อความ']),
        ],
        const [
          TermsSection(heading: 'หัวข้อ', body: ['\u200b\ufeff \u2060']),
        ],
        const [TermsSection(heading: 'หัวข้อ', body: [])],
      ]) {
        final digests = <String, String>{'fx-3': termsDigest(bad)};
        expect(termsContentProblems('fx-3', bad, digests), isNotEmpty);
      }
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
