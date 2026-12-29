# lib/features/profile/

SCR-10 — the profile tab of `core/widgets/app_bottom_nav_bar.dart`: the
signed-in identity, a menu, and sign out behind a confirm dialog.

```
presentation/
  screens/  # ProfileScreen — the only file in this feature
```

## Things worth knowing before touching this feature

- **No `data/`/`domain/` folder, and don't add one.** `ProfileScreen` reads
  `sessionProvider` and calls `signOutViewModelProvider.notifier.signOut()`,
  both published by `features/auth/`, so there is no repository call of this
  feature's own (root `CLAUDE.md`'s "a feature only has the layers it needs").
- **Menu (SCR-10 AC-2).** `คำสั่งซื้อของฉัน` uses `context.go` (orders is a
  tab); terms and privacy are two separate rows and use `context.push`, so back
  returns here. `ช่วยเหลือและติดต่อ` is text only — no ripple, no chevron, so
  it doesn't read as tappable. **No row may do nothing when tapped**;
  `profile_screen_test.dart` lists every tap target on the page from the
  semantics tree, so a new row has to be added there too.
- **The identity card claims nothing without a user.** A loading session shows
  a spinner, an empty one shows nothing. `เข้าสู่ระบบด้วยเบอร์โทร` appears
  only when there *is* a user and `email` is null.
- 🔴 **The identity line never shows a phone number.** `AuthUser` is
  `uid` + `email?` only; a phone-authenticated user has `email == null`, and
  the screen shows `AppStrings.profilePhoneLoginLabel` ("เข้าสู่ระบบด้วยเบอร์
  โทร") instead. This is a deliberate PII decision (`ADR-0037` Amendment 4
  A4-D2 #5, applying `ADR-0020` D9), not a gap — do **not** add a phone field
  to `AuthUser` just to fill this in. `home_screen_test.dart` and
  `profile_screen_test.dart` both assert no phone-shaped string ever renders
  here.
- **Sign-out requires confirmation.** `_confirmSignOut` shows an `AlertDialog`
  (`scrollable: true`, or it overflows on a small screen at large text sizes)
  before calling `signOut()`. Don't reintroduce a direct-signOut tap target
  anywhere in this feature. The copy must not promise that other devices are
  signed out or that access ends at once (AC-4: an access token stays valid
  until it expires).
- **While signing out** the button shows a spinner and is disabled. A failure
  shows `AuthErrorBanner` above the button (`onDarkGround: true` for contrast,
  wrapped in a live region); tapping the button again retries. The spinner
  carries the button's screen-reader name.
  See `features/auth/CLAUDE.md` for which failures count.
- **Dialog dismissal goes through `context.pop<bool>(...)`, not
  `Navigator.of(context)`.** `lib/` bans `Navigator` outright
  (`test/core/router/no_imperative_navigation_test.dart`, empty allowlist).
  `showDialog`'s default `useRootNavigator: true` puts the dialog on the same
  Navigator `go_router` manages, so `context.pop()` closes the dialog rather
  than the screen underneath — the same mechanism
  `condition_grade_guide_sheet.dart`'s close button uses, verified there for
  a bottom sheet rather than a dialog but resting on the identical Navigator
  plumbing (`core/CLAUDE.md`'s `router/` entry has the full explanation).
- Reachable at `AppRoutes.profilePath` (`/profile`), behind `AuthGate` — this
  screen reads `AuthUser`, which only exists once signed in. System back does
  not leave the app: `PopScope(canPop: false)` routes it to `/home`
  (`ADR-0037` A4-D2 #6), same as `orders/`.
- Bottom nav is `core/widgets/app_bottom_nav_bar.dart`'s `AppBottomNavBar` —
  shared with `home/` and `orders/`, not owned by this feature.
