/// The Closed Beta terms of sale — the text the buyer reads **and** the
/// version number the app sends with `POST /orders` (`ADR-0038` D3/D4), in
/// one file so the two can only change together.
///
/// 🔴 **The body is the owner's, not ours** (`ADR-0035` A5-D3, `ADR-0038`
/// D4/D5): nobody writes, paraphrases or "fills in" the terms in this file
/// except by pasting the text the owner approved. [kTermsSections] is empty
/// until that text arrives, and `test/features/terms/terms_content_test.dart`
/// is red for exactly that reason — it must stay red, not be skipped, until
/// the owner's text is in. No sample text, no lorem ipsum, no TODO strings.
///
/// To add the owner's text: append one [TermsSection] per heading, copying
/// the wording character for character, and **change [kTermsVersion] in the
/// same commit** (the server rejects a version it does not know with 409
/// `TERMS_VERSION_MISMATCH`, and the config on the server changes only
/// after this app ships — `ADR-0038` Consequences).
library;

/// The version of [kTermsSections] below. Sent as `terms_version` on
/// `POST /orders`; shown on the terms page. The only place the literal may
/// appear in `lib/` (guarded by `test/features/terms/terms_content_test.dart`).
const String kTermsVersion = 'beta-1';

/// One headed block of the terms. [body] is a list of paragraphs, rendered
/// in order.
class TermsSection {
  const TermsSection({required this.heading, required this.body});

  final String heading;
  final List<String> body;
}

/// The terms text, in reading order. Empty until the owner supplies it.
const List<TermsSection> kTermsSections = <TermsSection>[];

/// A version and the text it names, held together so nothing can show one and
/// send the other: `/terms`, the checkout card and `POST /orders` all read the
/// **same** value through `termsDocumentProvider`.
class TermsDocument {
  const TermsDocument({required this.version, required this.sections});

  final String version;
  final List<TermsSection> sections;
}

/// What the app ships: [kTermsVersion] with [kTermsSections].
const TermsDocument kTermsDocument = TermsDocument(
  version: kTermsVersion,
  sections: kTermsSections,
);
