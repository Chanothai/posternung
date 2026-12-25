# lib/features/terms/

SCR-08 slice T (`ADR-0038`) — the terms of sale the buyer accepts on `/checkout`.

```
presentation/
  terms_content.dart       # kTermsVersion + kTermsSections + kTermsDocument — text and version, one file
  providers/terms_providers.dart  # termsDocumentProvider — the one document `/terms` and `terms_version` read
  screens/terms_screen.dart  # TermsScreen (const, no arguments) · TermsBetaBadge (also used beside the checkbox)
```

## Things worth knowing before touching this feature

- **No `data/`/`domain/` folder.** Static text, same reasoning as `features/privacy/`.
- **Public route `/terms`** (`AppRoutes.termsPath`), like `/privacy`, but a *different* page: the
  privacy notice has no consent control (`ADR-0020` D2); acceptance of these terms is the
  checkbox on `/checkout` (`checkout/presentation/widgets/checkout_terms_acceptance.dart`).
- 🔴 **`kTermsSections` is the owner-approved `beta-1` text** (`ADR-0038` Amendment 1) — 7
  headings, one paragraph each, copied character for character from
  `../workspace/docs/legal/terms-beta-1.md` (below the `---`). AI does not edit, paraphrase or
  re-wrap it. The guard `test/features/terms/terms_content_test.dart` pins it by SHA-256
  (`_approvedDigests['beta-1']`, computed independently from the source file) — never skip it,
  never loosen it, never edit that digest.
- **Versioning (decided: first text ships as `beta-1`).** `beta-1` equals the server's default
  and has never been released to a user. After a version has been released, **any change to the
  text is a new version** — add a new key, bump `kTermsVersion`, release the app **first**, only
  then change the server's config (a mismatch is 409 `TERMS_VERSION_MISMATCH`, `ADR-0038`
  Consequences).
- **To put a new owner-approved text in** (one commit): (1) append one `TermsSection(heading: …, body:
  […])` per heading to `kTermsSections`, character for character; (2) keep or bump
  `kTermsVersion` (≤ 32 chars) per the rule above; (3) run the test — its failure message prints
  the SHA-256 of the text as it stands; (4) once the owner confirms that exact text, put
  `'<version>': '<digest>'` into `_approvedDigests` in the test file. The digest is of the JSON
  `[{"heading":…,"body":[…]}]` serialisation (`canonicalTermsText`), so one changed character,
  a moved paragraph or an added one all turn the test red. **Never edit the digest of a released
  version.** (No `crypto` package: the test carries its own SHA-256, checked against the
  published vectors.)
- **One document, one provider.** `termsDocumentProvider` holds `kTermsDocument` (version +
  sections). `TermsScreen` renders it and checkout's `termsVersionProvider` derives
  `terms_version` from it, so what the buyer can read and what the order names cannot diverge;
  tests override this one provider (`checkout_screen_test.dart` "H1", `terms_screen_test.dart`
  "route wiring"). The version literal is spelled only in `terms_content.dart` (a source scan
  enforces it).
- The "ฉบับทดลอง Closed Beta" badge is part of the rendered page and of the checkout card
  (`AC-19`) — not a comment. Page tests render a **fixture** by overriding
  `termsDocumentProvider` (`TermsScreen` takes no constructor argument), never the real constant.
