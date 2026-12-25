# lib/features/terms/

SCR-08 slice T (`ADR-0038`) — the terms of sale the buyer accepts on `/checkout`.

```
presentation/
  terms_content.dart       # kTermsVersion + kTermsSections — text and version, one file
  screens/terms_screen.dart  # TermsScreen · TermsBetaBadge (also used beside the checkbox)
```

## Things worth knowing before touching this feature

- **No `data/`/`domain/` folder.** Static text, same reasoning as `features/privacy/`.
- **Public route `/terms`** (`AppRoutes.termsPath`), like `/privacy`, but a *different* page: the
  privacy notice has no consent control (`ADR-0020` D2); acceptance of these terms is the
  checkbox on `/checkout` (`checkout/presentation/widgets/checkout_terms_acceptance.dart`).
- 🔴 **`kTermsSections` is empty on purpose** until the owner delivers the text (`ADR-0035`
  A5-D3 · `ADR-0038` D4/D5). AI does not write, paraphrase or sample it. The guard
  `test/features/terms/terms_content_test.dart` ("the terms body is not empty and contains no
  sample text") is **red until then** — never skip it, never loosen it.
- **To put the owner's text in:** append one `TermsSection(heading: …, body: [paragraphs…])` per
  heading to `kTermsSections`, character for character, and change `kTermsVersion` (≤ 32 chars)
  **in the same commit**. The server's current version changes only after the app ships
  (`ADR-0038` Consequences); a mismatch is 409 `TERMS_VERSION_MISMATCH`.
- **The version literal lives only in `terms_content.dart`.** `termsVersionProvider`
  (`checkout/presentation/providers/checkout_providers.dart`) reads `kTermsVersion`, the view
  model sends what that provider says, and a source scan in `terms_content_test.dart` fails if the
  literal is typed anywhere else under `lib/`.
- The "ฉบับทดลอง Closed Beta" badge is part of the rendered page and of the checkout card
  (`AC-19`) — not a comment. Page tests render a **fixture** passed to `TermsScreen`'s
  constructor, never the real constant.
