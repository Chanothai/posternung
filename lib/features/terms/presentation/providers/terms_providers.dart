import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../terms_content.dart';

/// The one terms document (version + text) the whole app uses (`ADR-0038`).
/// `TermsScreen` renders it and `termsVersionProvider` (checkout) derives the
/// `terms_version` of `POST /orders` from it, so the edition the buyer reads
/// and the edition the order names cannot diverge. Tests override this one
/// provider to prove both ends move together.
final Provider<TermsDocument> termsDocumentProvider = Provider<TermsDocument>(
  (ref) => kTermsDocument,
);
