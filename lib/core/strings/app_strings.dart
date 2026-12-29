/// UI copy centralized from Figma (PosterNung — Onboarding, Auth, Home).
abstract final class AppStrings {
  static const String appName = 'PosterNung';
  static const String comingSoonMessage = 'ฟีเจอร์นี้กำลังจะมาเร็ว ๆ นี้';

  // --- Onboarding ---
  static const String onboardingSkipButton = 'ข้าม';
  static const String onboardingHeroTitlePage1Prefix =
      'เป็นเจ้าของชิ้นส่วนหนึ่งของ\n';
  static const String onboardingHeroTitlePage1Emphasis =
      'ประวัติศาสตร์ภาพยนตร์';
  static const String onboardingBodyPage1 =
      'ค้นพบและสะสมโปสเตอร์ภาพยนตร์ต้นฉบับหายาก '
      'จากยุคที่คุณชื่นชอบ';
  static const String onboardingHeroTitlePage2Prefix =
      'ดูรายละเอียดได้เต็มที่\n';
  static const String onboardingHeroTitlePage2Emphasis = 'ก่อนตัดสินใจ';
  static const String onboardingBodyPage2 =
      'ซูมดูรูปได้ทุกใบ และดูข้อมูลที่เรามีของโปสเตอร์ชิ้นนั้น';
  static const String onboardingHeroTitlePage3Prefix = 'สินค้ามีจำนวนจำกัด\n';
  static const String onboardingHeroTitlePage3Emphasis = '— ชิ้นเดียวในโลก';
  static const String onboardingStockBadge = 'เหลือ 1\nชิ้นสุดท้าย';
  static const String onboardingBodyPage3 =
      'ของหายากหมดเร็วมาก เมื่อโปสเตอร์ชิ้นพิเศษถูกขายไปแล้ว '
      'มันจะหายไปจากคลังตลอดกาล';
  static const String onboardingNextButton = 'ถัดไป';
  static const String onboardingGetStartedButton = 'เริ่มต้นใช้งาน';

  // --- Auth ---
  static const String authHeadingRegister = 'สร้างบัญชีใหม่';
  static const String authHeadingLogin = 'ยินดีต้อนรับกลับ';
  static const String authSubtitleRegister =
      'กรอกข้อมูลเพื่อเริ่มต้นสะสมโปสเตอร์ของคุณ';
  static const String authSubtitleLogin = 'กรอกข้อมูลของคุณเพื่อเข้าสู่คลัง';

  // --- Auth: method tabs (email / phone) ---
  static const String authMethodEmailTab = 'อีเมล';
  static const String authMethodPhoneTab = 'เบอร์โทรศัพท์';
  static const String authPhoneLabel = 'หมายเลขโทรศัพท์';
  static const String authPhoneHint = '81 234 5678';
  static const String authPhoneValidationError = 'กรอกเบอร์โทรศัพท์ให้ถูกต้อง';
  static const String authPhoneHeading = 'เข้าสู่ระบบด้วยเบอร์โทรศัพท์';
  static const String authPhoneSubtitle = 'กรอกเบอร์โทรศัพท์เพื่อรับรหัสยืนยัน';
  static const String authSubmitPhoneOtp = 'ส่งรหัส OTP';

  static const String authEmailLabel = 'อีเมลหรือเบอร์โทรศัพท์';
  static const String authEmailHint = 'you@example.com';
  static const String authEmailValidationError = 'กรอกอีเมลให้ถูกต้อง';
  static const String authPasswordLabel = 'รหัสผ่าน';
  static const String authForgotPassword = 'ลืมรหัสผ่าน?';
  static const String authPasswordHint = '••••••••';
  static const String authPasswordValidationError =
      'รหัสผ่านต้องมีอย่างน้อย 6 ตัวอักษร';
  static const String authSubmitRegister = 'สร้างบัญชี';
  static const String authSubmitLogin = 'เข้าสู่ระบบ';
  static const String authOrDivider = 'หรือดำเนินการต่อด้วย';
  static const String authGoogleSignIn = 'เข้าสู่ระบบด้วย Google';
  // `authAppleSignIn` removed under ADR-0021 D4 — Sign in with Apple was
  // deleted end-to-end, not just hidden (see `docs/social-login-setup.md`
  // for the App Store condition that brings it back).
  static const String authTogglePromptRegister = 'มีบัญชีอยู่แล้ว? ';
  static const String authTogglePromptLogin = 'ยังไม่มีบัญชี? ';
  static const String authMobileOnlyMessage = 'รองรับเฉพาะบนมือถือ';
  // `authGenericErrorMessage`/`authGateErrorPrefix` (English placeholder
  // strings) removed under ADR-0017 — the raw-error-text paths that used
  // them (`_messageFor`'s sentinel check, `auth_gate.dart`'s `$error`
  // interpolation) are gone; `authErrorGeneric` below is the one Thai
  // fallback line now.

  // --- Auth: OTP verification ---
  static const String authOtpHeading = 'ยืนยันเบอร์โทรศัพท์ของคุณ';
  static const String authOtpSubtitlePrefix = 'กรอกรหัส 6 หลักที่เราส่งไปยัง';
  static const String authOtpResendPrompt = 'ไม่ได้รับรหัส? ';
  static const String authOtpResendAction = 'ส่งรหัสอีกครั้ง';
  static const String authOtpResendCountdownPrefix = 'ส่งรหัสอีกครั้งได้ใน ';
  static const String authOtpResendCountdownSuffix = ' วินาที';

  // --- Auth: email verification (ADR-0021 D2) — reached after register, or
  // after a `password`-provider login whose backend exchange answered
  // 403 OAUTH_EMAIL_NOT_VERIFIED. No Figma spec exists for this screen.
  static const String authEmailVerificationHeading = 'ยืนยันอีเมลของคุณ';
  static const String authEmailVerificationSubtitlePrefix =
      'เราได้ส่งอีเมลยืนยันไปที่';
  static const String authEmailVerificationInstructions =
      'กรุณาตรวจสอบกล่องจดหมายและกดลิงก์ยืนยัน '
      'แล้วกลับมากดตรวจสอบสถานะที่นี่';
  // Firebase's verification sender (`noreply@<project>.firebaseapp.com`)
  // has no store SPF/DKIM, so Gmail routes it to spam — confirmed on-device
  // 2026-08-10 (SCR-02 known_gap). Deliberately environment-agnostic: never
  // name the sender address here, it's flavor-specific (`sit` today) and
  // would go stale the moment `production` builds.
  static const String authEmailVerificationSpamHint =
      'ถ้าไม่เห็นอีเมลในกล่องจดหมาย ให้ดูในถังจดหมายขยะ (สแปม) ด้วย';
  static const String authEmailVerificationCheckButton = 'ตรวจสอบสถานะ';
  static const String authEmailVerificationNotYetMessage =
      'ยังไม่พบการยืนยัน กรุณายืนยันอีเมลก่อน แล้วลองอีกครั้ง';
  static const String authEmailVerificationResendPrompt = 'ไม่ได้รับอีเมล? ';
  static const String authEmailVerificationResendAction = 'ส่งอีเมลอีกครั้ง';
  static const String authEmailVerificationResendCountdownPrefix =
      'ส่งอีเมลอีกครั้งได้ใน ';
  static const String authEmailVerificationResendCountdownSuffix = ' วินาที';
  static const String authEmailVerificationBackToLoginPrompt = 'เปลี่ยนใจ? ';

  // --- Auth error display (friendly Thai message + raw code) ---
  // Shown on the login screen when sign-in fails. The raw error code is
  // rendered on a second line prefixed with authErrorCodeLabel; the message
  // is a friendly Thai line — mapped per known Firebase code below, or taken
  // straight from the backend's already-Thai `{error_code, message}` envelope.
  static const String authErrorCodeLabel = 'รหัสข้อผิดพลาด: ';
  static const String authErrorGeneric = 'เกิดข้อผิดพลาด กรุณาลองใหม่อีกครั้ง';
  // ADR-0021 D3 — the one code whose error banner gets a button
  // (AuthErrorBanner gates this on `code`, not on which screen shows it).
  static const String authRetryButton = 'ลองใหม่';
  static const String authErrorNetwork =
      'เชื่อมต่อเครือข่ายไม่สำเร็จ กรุณาตรวจสอบอินเทอร์เน็ต';
  static const String authErrorServer =
      'เซิร์ฟเวอร์ขัดข้อง กรุณาลองใหม่ภายหลัง';
  // ADR-0036 D3 — shown by `AuthGate` when the session is still *pending*
  // past its own 5s deadline: nothing has failed yet, so there is no error
  // code to render and no `authErrorDisplayFor` mapping to reach for. The
  // wording deliberately describes waiting, not failure, because the request
  // really is still in flight — `api_client.dart`'s `receiveTimeout` is 20s
  // and the session may still answer, in which case the user goes to /home
  // (D3.1). It must not read as "you are signed out".
  static const String authSessionSlowMessage =
      'ใช้เวลานานกว่าปกติ กรุณาตรวจสอบอินเทอร์เน็ตของคุณ';
  // Firebase (email/password) codes → Thai.
  static const String authErrorInvalidEmail = 'อีเมลไม่ถูกต้อง';
  static const String authErrorUserDisabled = 'บัญชีนี้ถูกระงับการใช้งาน';
  static const String authErrorUserNotFound = 'ไม่พบบัญชีผู้ใช้นี้';
  static const String authErrorWrongPassword = 'รหัสผ่านไม่ถูกต้อง';
  static const String authErrorInvalidCredential =
      'อีเมลหรือรหัสผ่านไม่ถูกต้อง';
  // Flow-neutral wording — the same Firebase code covers both too-many
  // login attempts and too-many SMS sends.
  static const String authErrorTooManyRequests =
      'ทำรายการบ่อยเกินไป กรุณาลองใหม่ภายหลัง';
  // ADR-0021 D2 — this address already has an account (verified or not); the
  // fix is to log in with it, not create a second one, so the message points
  // there instead of just stating the fact.
  static const String authErrorEmailAlreadyInUse =
      'อีเมลนี้มีบัญชีอยู่แล้ว กรุณาเข้าสู่ระบบแทน';
  static const String authErrorWeakPassword = 'รหัสผ่านคาดเดาง่ายเกินไป';
  static const String authErrorOperationNotAllowed =
      'ยังไม่เปิดใช้งานวิธีเข้าสู่ระบบนี้';
  // Firebase (phone) codes → Thai.
  static const String authErrorInvalidPhoneNumber = 'หมายเลขโทรศัพท์ไม่ถูกต้อง';
  static const String authErrorInvalidVerificationCode = 'รหัสยืนยันไม่ถูกต้อง';
  static const String authErrorInvalidVerificationId =
      'รหัสยืนยันหมดอายุ กรุณาขอรหัสใหม่';
  static const String authErrorMissingVerificationCode = 'กรุณากรอกรหัสยืนยัน';
  static const String authErrorSessionExpired = 'เซสชันหมดอายุ กรุณาขอรหัสใหม่';
  static const String authErrorQuotaExceeded =
      'ระบบส่ง SMS เต็มโควตาชั่วคราว กรุณาลองใหม่ภายหลัง';
  static const String authErrorMissingClientIdentifier =
      'ไม่สามารถยืนยันตัวตนแอปได้ กรุณาลองใหม่อีกครั้ง';
  static const String authErrorCaptchaCheckFailed =
      'ยืนยันตัวตนไม่สำเร็จ กรุณาลองใหม่อีกครั้ง';
  static const String authErrorCredentialAlreadyInUse =
      'หมายเลขนี้ถูกใช้กับบัญชีอื่นแล้ว';
  // Firebase (social — Google) codes → Thai.
  static const String authErrorAccountExistsWithDifferentCredential =
      'อีเมลนี้เคยสมัครไว้ด้วยวิธีอื่นแล้ว กรุณาเข้าสู่ระบบด้วยวิธีเดิม';

  // --- Home ---
  static const String homeSectionAllPosters = 'โปสเตอร์ทั้งหมด';
  // `homeNav*` moved off home-only meaning under SCR-07 B7 — they now label
  // `core/widgets/app_bottom_nav_bar.dart`'s 3 tabs, shared by Home, the
  // orders screen, and Profile. Names kept as `homeNav*` (not renamed
  // to `navHome`/`navProfile`) because they still read correctly and a
  // rename would be pure churn — see `core/CLAUDE.md`'s note on genuinely
  // shared wording keeping one constant across features.
  static const String homeNavHome = 'หน้าหลัก';
  static const String homeNavOrders = 'คำสั่งซื้อ';
  static const String homeNavProfile = 'โปรไฟล์';
  static const String homeBrandTitle = 'หน้าหลัก';
  static const String homeSearchPlaceholder =
      'Search movies, directors, years...';

  // --- Home / Discover catalog list (SCR-03, GET /posters) ---
  /// AC-4 — a poster that is no longer for sale must say so on the card
  /// itself, rather than looking buyable until the user taps into it.
  static const String homePosterSoldBadge = 'ขายแล้ว';

  /// Covers `reserved` **and** a status this client doesn't recognize —
  /// both mean "we can't tell the user this is buyable", and neither is
  /// worth a distinct word here.
  static const String homePosterUnavailableBadge = 'ไม่พร้อมขาย';
  static const String homePostersEmptyTitle = 'ยังไม่มีโปสเตอร์ให้ชมตอนนี้';
  static const String homePostersEmptyBody =
      'เรากำลังคัดโปสเตอร์ต้นฉบับชิ้นใหม่เข้าร้าน กลับมาดูอีกครั้งเร็ว ๆ นี้';
  static const String homePostersErrorTitle = 'โหลดรายการโปสเตอร์ไม่สำเร็จ';
  static const String homePostersErrorBody =
      'กรุณาตรวจสอบการเชื่อมต่ออินเทอร์เน็ตแล้วลองใหม่อีกครั้ง';
  static const String homePostersRetryCta = 'ลองใหม่อีกครั้ง';
  static const String homeWishlistButtonTooltip = 'เพิ่มลงรายการที่อยากได้';

  /// Shown above the pager while the catalog has more rows than the grid is
  /// holding, so the button says how much more there is rather than just
  /// "more". `{shown}`/`{total}` are substituted at the call site. Hidden
  /// once everything is loaded — "แสดง 7 จาก 7" states the obvious.
  static const String homeCatalogShownOfTotal =
      'แสดง {shown} จาก {total} รายการ';

  /// The pager itself. An earlier round of SCR-03 had this button raise a
  /// coming-soon snackbar with no pagination behind it; it now appends a
  /// real page (`GET /posters?offset=`), and must never go back to being
  /// decorative — a control that loads nothing reads as broken.
  static const String homeLoadMoreButton = 'โหลดเพิ่มเติม';
  static const String homeLoadMoreLoading = 'กำลังโหลด...';

  /// A page *after* the first failed. Deliberately its own copy rather than
  /// [homePostersErrorTitle]: nothing on screen is broken, the grid the user
  /// is reading is intact, and only the extra rows are missing.
  static const String homeLoadMoreErrorBody =
      'โหลดรายการเพิ่มเติมไม่สำเร็จ กรุณาลองใหม่อีกครั้ง';

  // --- Condition grade guide (shared bottom sheet — ADR-0003, used from
  // ConditionGradeIndicator in core/widgets/) ---
  static const String conditionGuideTitle = 'คู่มือระดับสภาพสินค้า';
  static const String conditionGuideSubtitle =
      'เรียงจากสภาพดีที่สุดไปแย่ที่สุด ตามมาตรฐานที่วงการนักสะสมใช้';
  static const String conditionGuideCurrentBadge = 'สภาพชิ้นนี้';
  static const String conditionGradeUnspecifiedLabel = 'ไม่ระบุสภาพ';

  /// Tooltip / semantic label of the sheet's close button. The button itself
  /// is not decoration: with all 8 grades listed the sheet fills the screen,
  /// leaving no barrier to tap and no non-scrolling area to drag — verified
  /// on device 2026-08-06, where the guide could not be dismissed at all.
  static const String conditionGuideCloseLabel = 'ปิด';

  // --- Condition grade guide: wear-trace list (ADR-0016 AC-3a) ---
  /// Prefix before the joined [PosterConditionGradeX.wearTraces] list —
  /// draft wording, content of the list itself locked to BL-60's
  /// vocabulary by D9 (see the getter's doc comment), but this label is
  /// not part of that lock.
  static const String conditionGuideTracesLabel = 'ร่องรอยที่อาจพบ: ';

  /// Shown instead of [conditionGuideTracesLabel] when
  /// [PosterConditionGradeX.wearTraces] is empty (`mint` only) — the trace
  /// section must never be blank, per the guide sheet's own test suite.
  static const String conditionGuideNoTracesLabel =
      'ไม่มีร่องรอยที่สังเกตเห็นได้';

  // --- Condition grade guide: Fine ↔ Very Good boundary callout
  // (ADR-0016 D3(ข) — the one pair of adjacent grades collectors' English
  // naming reads backwards on, and the reason SCR-11 exists at all per
  // ADR-0003). Draft wording — flagged for GATE 3.
  static const String conditionGuideFineVeryGoodCalloutTitle =
      'จุดที่มักเข้าใจผิด';
  static const String conditionGuideFineVeryGoodCalloutBody =
      '"Fine" อยู่เหนือ "Very Good" บนสเกลนี้ แม้ชื่อจะฟังดูสวนทางกัน — '
      'ชื่อเรียกเป็นคำศัพท์มาตรฐานที่วงการนักสะสมใช้ ไม่ได้เรียงตามความหมาย'
      'ในภาษาอังกฤษทั่วไป';

  // --- Poster Detail (SCR-05) ---
  // Says *why* to zoom, not how — inspecting condition before buying is the
  // job (BR-05/ADR-0003), and a gesture instruction would go stale the
  // moment the affordance changes.
  static const String posterDetailZoomHint = 'ดูรายละเอียดสภาพ';
  static const String posterDetailZoomInTooltip = 'ขยายดูรายละเอียดสภาพ';
  static const String posterDetailZoomOutTooltip = 'ย่อกลับ';
  static const String posterDetailSingleStockNotice =
      'มีชิ้นเดียว ของหายากที่เมื่อขายแล้วจะไม่กลับมาอีก';
  static const String posterDetailReservedNotice =
      'ขณะนี้มีผู้อื่นกำลังจองโปสเตอร์ชิ้นนี้อยู่';
  // SCR-07 B3 — shown on `available` and `reserved` alike (ADR-0037 D4,
  // AC-15); never disabled based on `status`. See
  // `poster/presentation/widgets/poster_buy_now_button.dart`.
  static const String posterDetailBuyNowButtonLabel = 'ซื้อเลย';
  static const String posterDetailSoldTitle = 'โปสเตอร์ชิ้นนี้ถูกซื้อไปแล้ว';
  static const String posterDetailSoldBody =
      'ของชิ้นนี้มีเพียงชิ้นเดียวและมีผู้ซื้อไปเรียบร้อยแล้วระหว่างที่คุณกำลังดูอยู่';
  static const String posterDetailSoldCta = 'เลือกดูโปสเตอร์ชิ้นอื่น';
  // 🔴 ADR-0014 D1/D27 — ลบสามค่าคงที่ของบล็อก "ความถูกต้องแท้จริง" ออกเมื่อ
  // 2026-08-07 (`posterDetailAuthenticitySectionTitle` ·
  // `posterDetailAuthenticVerifiedLabel` · `posterDetailAuthenticUnverifiedLabel`)
  // **ห้ามเขียนกลับมาไม่ว่าถ้อยคำใด** — D1 ห้ามอ้างว่าร้านตรวจความแท้ และป้ายฝั่งลบ
  // ("ยังไม่ผ่าน…") ก็ยืนยันว่ามีการตรวจแบบนั้นอยู่จริงเหมือนกัน
  static const String posterDetailDetailsSectionTitle = 'รายละเอียด';
  static const String posterDetailProvenanceLabel = 'ที่มา (Provenance)';
  static const String posterDetailSizeLabel = 'ขนาด';
  static const String posterDetailDescriptionLabel = 'คำอธิบายเพิ่มเติม';

  // --- Poster Detail (SCR-05, ADR-0011) — accordion row labels (left-hand
  // header) for the 9 new attribute fields. Only 4 of the 9 fields land a
  // row here (`poster_type` · `release_date_text` · `copyright_year` ·
  // `restoration_note`) plus `release_region` when it is specifically
  // `UNKNOWN` (ADR-0011 §D1′/§D9) — `year`/`size_format` moved to the
  // subtitle (§D4′) and `release_date` is never shown on screen (§D3). The
  // row *values* for enum fields come from the enum's own `label` (e.g.
  // `PosterTypeX.label`), per §D5 — only the header text belongs here.
  static const String posterDetailPosterTypeLabel = 'ชนิดของใบ (Poster Type)';
  static const String posterDetailReleaseDateTextLabel =
      'วันฉายตามที่พิมพ์บนใบ';
  static const String posterDetailCopyrightYearLabel = 'ปีลิขสิทธิ์บนใบ';
  static const String posterDetailRestorationNoteLabel = 'รายละเอียดการบูรณะ';
  static const String posterDetailReleaseRegionLabel = 'ภูมิภาคที่ฉาย';
  static const String posterDetailNotFoundTitle = 'ไม่พบโปสเตอร์นี้';
  static const String posterDetailNotFoundBody =
      'โปสเตอร์นี้อาจถูกลบออกไปแล้ว หรือลิงก์ไม่ถูกต้อง';
  static const String posterDetailNotFoundCta = 'กลับหน้าหลัก';
  static const String posterDetailErrorTitle = 'เกิดข้อผิดพลาด';
  static const String posterDetailErrorBody =
      'ไม่สามารถโหลดข้อมูลโปสเตอร์ได้ กรุณาลองใหม่อีกครั้ง';
  static const String posterDetailErrorRetryCta = 'ลองใหม่อีกครั้ง';
  static const String posterDetailBackButtonTooltip = 'ย้อนกลับ';

  // --- External reference link (ADR-0014 D1 · Amendment D11-D16) ---
  //
  // 🔴 NOT WIRED TO ANY UI YET, AND MUST NOT BE. Rendering anything about
  // `verification_*` is blocked by ADR-0014 D5.1 until OD-2 (legal review)
  // closes. These strings exist so the wording is settled *before* the SCR-05
  // round, not so someone can hook them up early. The negative test
  // `test/features/poster/verification_fields_not_wired_test.dart` still guards
  // `lib/` — these constants are deliberately named without `verification` so
  // they do not trip it, which is exactly why this comment has to say so.
  //
  // 🔴 FORBIDDEN VOCABULARY — for this dialog and every other string that
  // talks about a reference source: น่าเชื่อถือ · มาตรฐานสากล · ทางการ ·
  // ยืนยันได้ · ที่ทั่วโลกยอมรับ, or anything of that kind. Vouching for the
  // *source* is the same unprovable claim as vouching for the *product*, just
  // moved one step away — which is the whole thing ADR-0014 D1 forbids.
  //
  // 🔴 MUST open in the device browser (`url_launcher` with
  // `LaunchMode.externalApplication`) — never an in-app WebView, which makes
  // someone else's site look like our content. Android 11+ needs a `<queries>`
  // entry in the manifest or `canLaunchUrl` returns false silently.
  // `url_launcher` is not in `pubspec.yaml` yet — adding it belongs to the
  // round that wires this up.
  static const String externalLinkDialogTitle = 'เปิดเว็บไซต์ภายนอก';
  static const String externalLinkDialogBody =
      'ลิงก์นี้จะเปิดในเบราว์เซอร์ของเครื่องคุณ '
      'IMP Awards เป็นคลังภาพโปสเตอร์ที่เราใช้ค้นแบบ ไม่ใช่เว็บไซต์ของเรา';
  static const String externalLinkDialogCancelCta = 'ยกเลิก';
  static const String externalLinkDialogConfirmCta = 'เปิดลิงก์';

  // --- Orders (SCR-09 small version, ADR-0035 Amendment 7) ---
  // Wording of the six badges and their notes is A7-D7 (owner-approved; the
  // overdue note was replaced by A13-D5):
  // "การชำระเงิน", never "สลิป" (D1 removed the slip from the app).

  /// LINE account that stands in for a "report a problem" button (A7-D5 —
  /// same account as the PDPA channel, `ADR-0020` D15). Shown as text with a
  /// copy button; there is deliberately no deep link (no `url_launcher`).
  static const String supportLineId = '@frameshine';

  static const String ordersTitle = 'คำสั่งซื้อของฉัน';
  static const String ordersEmptyTitle = 'ยังไม่มีคำสั่งซื้อ';
  static const String ordersEmptyBody =
      'เมื่อคุณสั่งซื้อโปสเตอร์ รายการจะมาแสดงที่นี่';
  static const String ordersErrorTitle = 'โหลดคำสั่งซื้อไม่สำเร็จ';
  static const String ordersErrorBody =
      'เกิดข้อผิดพลาดบางอย่าง กรุณาลองใหม่อีกครั้ง';
  static const String ordersErrorRetryCta = 'ลองใหม่';
  static const String ordersTruncatedPrefix = 'แสดง ';
  static const String ordersTruncatedMiddle = ' รายการล่าสุด จากทั้งหมด ';
  static const String ordersTruncatedSuffix = ' รายการ';

  static const String ordersSupportNotice =
      'มีปัญหาหรือคำถามเกี่ยวกับคำสั่งซื้อ ติดต่อ LINE $supportLineId';
  static const String ordersCopyLineTooltip = 'คัดลอก LINE ID';
  static const String ordersCopyLineDone = 'คัดลอก LINE ID แล้ว';

  static const String ordersCopyOrderNoTooltip = 'คัดลอกเลขคำสั่งซื้อ';
  static const String ordersCopyOrderNoDone = 'คัดลอกเลขคำสั่งซื้อแล้ว';
  static const String ordersCopyTrackingTooltip = 'คัดลอกเลขพัสดุ';
  static const String ordersCopyTrackingDone = 'คัดลอกเลขพัสดุแล้ว';

  static const String ordersStatusAwaitingPayment = 'รอชำระเงิน';
  static const String ordersStatusPaymentOverdue = 'หมดเวลาชำระ';
  static const String ordersStatusPaymentReview = 'รอตรวจสอบการชำระเงิน';
  static const String ordersStatusAwaitingShipment =
      'ยืนยันการชำระเงินแล้ว รอจัดส่ง';
  static const String ordersStatusPaymentRejected = 'การชำระเงินถูกปฏิเสธ';
  static const String ordersStatusShipped = 'จัดส่งแล้ว';

  // A8-D1 — the four closed states.
  static const String ordersStatusCompleted = 'คำสั่งซื้อสำเร็จ';
  static const String ordersStatusCancelled = 'ยกเลิกแล้ว';
  static const String ordersStatusRefunded = 'คืนเงินแล้ว';
  static const String ordersStatusDisputed = 'อยู่ระหว่างตรวจสอบปัญหา';

  /// Neutral badge for a status this build doesn't know. Says nothing about
  /// *why* — see `orderDisplayStatusOf`.
  static const String ordersStatusOther = 'สถานะอื่น ๆ';

  /// 🔴 Says the order *will be* cancelled, never that it was: overdue is a
  /// display value until the server cancels the order (`ADR-0035` A13-D1,
  /// `ADR-0034` A2). Owner-approved wording (A13-D5) — no number of minutes,
  /// because the wait is server config. Names the "ฉันโอนแล้ว" button
  /// ([paymentClaimCta]) on the payment page.
  static const String ordersOverdueNote =
      'เลยกำหนดชำระแล้ว คำสั่งซื้อจะถูกยกเลิกอัตโนมัติ '
      'หากโอนเงินแล้ว กรุณากด "ฉันโอนแล้ว" โดยเร็ว '
      'หรือติดต่อ LINE $supportLineId';
  static const String ordersRejectedReasonPrefix = 'เหตุผล: ';
  static const String ordersCarrierPrefix = 'ขนส่ง: ';
  static const String ordersTrackingPrefix = 'เลขพัสดุ: ';

  /// A8-D2 — followed by a date (no time).
  static const String ordersShippedAtPrefix = 'จัดส่งเมื่อ ';

  /// A8-D3 — followed by a date and a 24h time. A display value only.
  static const String ordersPayByPrefix = 'โปรดชำระภายใน ';
  static const String ordersShippedProblemNote =
      'พบปัญหาเกี่ยวกับสินค้า ติดต่อ LINE $supportLineId '
      'ภายใน 7 วันหลังได้รับสินค้า';

  // --- Payment (SCR-08 · `ADR-0035` A12 · `ADR-0029` A3) ---
  // The six sentences below are the owner's approved wording
  // (`docs/screens.yaml` SCR-08, 2026-12-25) — verbatim, separators
  // included. `payment_wording_test.dart` pins each one against a literal
  // copy of the registry text, so editing one here fails a test rather than
  // drifting quietly.

  /// "หลังสั่งซื้อ" — shown while the buyer can still pay.
  static const String paymentHeldNotice =
      'โปสเตอร์ใบนี้ถูกกันไว้ให้คุณแล้ว กรุณาชำระเงินภายในเวลาที่กำหนด';

  /// "เลขคำสั่งซื้อ" — under the order number.
  static const String paymentOrderNoHint = 'กรุณาใส่เลขนี้ในบันทึกช่วยจำตอนโอน';

  /// "ยอด" — under the amount.
  static const String paymentAmountHint = 'กรุณาโอนให้ตรงยอดนี้';

  /// "หมดเวลา". Names the "ฉันโอนแล้ว" button ([paymentClaimCta]), which the
  /// overdue face shows (`ADR-0035` A12-D3).
  static const String paymentOverdueNotice =
      'หมดเวลาชำระแล้ว กรุณาอย่าโอนเงิน · '
      'หากโอนไปแล้ว กด "ฉันโอนแล้ว" หรือติดต่อ LINE $supportLineId';

  /// "ยังไม่ตั้งบัญชี" — also what a `bank_transfer: null` on a still-payable
  /// order says (the app has no account to show).
  static const String paymentNotConfiguredNotice =
      'ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน';

  /// "หลังแจ้งโอน" — an order in `PAYMENT_REVIEW`.
  static const String paymentReviewNotice =
      'โปสเตอร์ใบนี้ยังถูกกันไว้ให้คุณระหว่างรอตรวจสอบ · '
      'ส่งสลิปให้ร้านได้ทาง LINE $supportLineId';

  /// "ปุ่มแจ้งโอน".
  static const String paymentClaimCta = 'ฉันโอนแล้ว';

  /// "ทางเข้า" — the button to the payment page, after ordering and on an
  /// order card that is still waiting for payment.
  static const String paymentEntryCta = 'ไปชำระเงิน';

  /// "กดถี่เกินไป" — the 429 on the claim.
  static const String paymentClaimRateLimited = 'คุณกดถี่เกินไป กรุณารอสักครู่';

  // Not in the owner's approved list — labels and titles this screen cannot
  // do without. Listed in the SCR-08 reports for approval.

  /// The claim did not go through (network, 5xx). Pressing again is safe.
  static const String paymentClaimFailed = 'แจ้งโอนไม่สำเร็จ กรุณาลองอีกครั้ง';

  static const String paymentTitle = 'ชำระเงิน';
  static const String paymentCountdownLabel = 'เหลือเวลาชำระเงิน';

  /// "กำลังตรวจสอบ" — owner-approved at GATE 2 (`ADR-0035` A12-D6).
  static const String paymentCheckingNotice =
      'กำลังตรวจสอบสถานะการชำระเงิน กรุณาอย่าเพิ่งโอนเงิน';
  static const String paymentUpdatingLabel = 'กำลังอัปเดตข้อมูล';
  static const String paymentFieldBank = 'ธนาคาร';
  static const String paymentFieldAccountName = 'ชื่อบัญชี';
  static const String paymentFieldAccountNo = 'เลขบัญชี';
  static const String paymentFieldPromptPay = 'พร้อมเพย์';
  static const String paymentFieldAmount = 'ยอดโอน';

  /// Copy buttons read `คัดลอก` + field name, and confirm with the same plus
  /// `แล้ว` — composed, so a new field cannot get one half and not the other.
  static const String paymentCopyPrefix = 'คัดลอก';
  static const String paymentCopiedSuffix = 'แล้ว';

  static const String paymentErrorTitle = 'โหลดข้อมูลการชำระเงินไม่สำเร็จ';
  static const String paymentNotFoundTitle = 'ไม่พบคำสั่งซื้อนี้';
  static const String paymentNotFoundBody =
      'กรุณากลับไปตรวจสอบรายการคำสั่งซื้อของคุณ';
  static const String paymentNotFoundCta = 'ไปที่คำสั่งซื้อ';

  // --- Profile (SCR-07 B7) ---
  // `profilePhoneLoginLabel` is what a phone-authenticated user sees in
  // place of an identity line — `AuthUser` carries no phone number, and
  // A4-D2 #5 forbids adding one just to show it here (ADR-0020 D9, no new
  // PII surface).
  static const String profilePhoneLoginLabel = 'เข้าสู่ระบบด้วยเบอร์โทร';
  static const String profileSupportTitle = 'ช่วยเหลือและติดต่อ';
  static const String profileSupportLine = 'LINE $supportLineId';
  static const String profileSignOutButton = 'ออกจากระบบ';
  static const String profileSignOutConfirmTitle = 'ยืนยันการออกจากระบบ';
  static const String profileSignOutConfirmBody = 'ต้องการออกจากระบบใช่หรือไม่';
  static const String profileSignOutConfirmCancel = 'ยกเลิก';
  static const String profileSignOutConfirmConfirm = 'ออกจากระบบ';

  /// What a screen reader hears on the button while it shows only a spinner.
  static const String profileSigningOut = 'กำลังออกจากระบบ';
  static const String profileSignOutFailed =
      'ออกจากระบบไม่สำเร็จ กรุณาลองใหม่อีกครั้ง';

  // --- Checkout (SCR-07 B1/B2/B4/B5) ---

  static const String checkoutCountdownLabel = 'เหลือเวลาก่อนการจองหมดอายุ';

  static const String checkoutSummaryTitle = 'สรุปรายการ';
  static const String checkoutSummaryProductPriceLabel = 'ราคาสินค้า';
  static const String checkoutSummaryShippingFeeLabel = 'ค่าจัดส่ง';

  /// F3 — a fixed literal, not `formatThbPrice('0')`: `PosterDetail` (all
  /// `CheckoutOrderSummary` has before an order exists) carries no
  /// `shipping_fee` field in the contract at all (`docs/api/openapi.yaml`),
  /// so there is nothing from the backend to format here. Tied to SCR-07's
  /// registry `known_gaps` AC-3 (no per-listing shipping calculation in
  /// Closed Beta) — the day a real shipping fee exists, this constant is
  /// what has to go, not just its call site.
  static const String checkoutSummaryShippingFeeFree = '฿0';

  /// AC-3 — 🔴 exact wording locked 2026-09-15 by the owner. Do not paraphrase.
  static const String checkoutSummaryShippingNote =
      'ค่าส่งรวมในราคาแล้ว โปสเตอร์ส่งในท่อแข็งหรือแฟ้มแข็งแบบแบน '
      'ตามสภาพและขนาดของใบนั้น';

  static const String checkoutFormSectionTitle = 'ที่อยู่จัดส่ง';
  static const String checkoutFormRecipientNameLabel = 'ชื่อผู้รับ';
  static const String checkoutFormRecipientPhoneLabel = 'เบอร์โทรผู้รับ';
  static const String checkoutFormAddressLineLabel = 'ที่อยู่';
  static const String checkoutFormSubDistrictLabel = 'ตำบล/แขวง';
  static const String checkoutFormDistrictLabel = 'อำเภอ/เขต';
  static const String checkoutFormProvinceLabel = 'จังหวัด';
  static const String checkoutFormPostalCodeLabel = 'รหัสไปรษณีย์';
  static const String checkoutFormOptionalSuffix = ' (ไม่บังคับ)';
  static const String checkoutFormRequiredError = 'กรุณากรอกข้อมูลนี้ให้ครบ';

  static const String checkoutPrivacyLinkText =
      'อ่านประกาศเกี่ยวกับความเป็นส่วนตัว';

  static const String checkoutSubmitButtonLabel = 'ยืนยันคำสั่งซื้อ';
  static const String checkoutBackButtonTooltip = 'ย้อนกลับ';
  static const String checkoutRetryButtonLabel = 'ลองใหม่อีกครั้ง';

  static const String checkoutReservationLostTitle = 'การจองนี้ใช้ไม่ได้แล้ว';
  static const String checkoutReservationLostBackCta = 'กลับไปหน้าโปสเตอร์';

  // --- Checkout — orders error table (SCR-07 AC-4/AC-9/AC-10, GATE 1 §4) ---
  static const String checkoutErrorReservationNotFound =
      'การจองนี้ใช้ไม่ได้แล้ว กรุณากดซื้อเลยใหม่';
  static const String checkoutErrorReservationExpired =
      'การจองหมดเวลาแล้ว ถ้ายังว่างกดซื้อเลยใหม่ได้';
  static const String checkoutErrorReservationUsed = 'การจองนี้ถูกใช้ไปแล้ว';
  static const String checkoutErrorPosterGoneAtOrder = 'โปสเตอร์นี้ไม่ว่างแล้ว';
  static const String checkoutErrorValidation =
      'กรุณาตรวจสอบข้อมูลที่อยู่อีกครั้ง';

  // --- Checkout — reserve error table (prepared for B3, not called yet) ---
  static const String checkoutErrorBuyerIsSeller =
      'คุณเป็นผู้ขายของรายการนี้ จึงซื้อเองไม่ได้';
  static const String checkoutErrorAlreadyReserved =
      'มีผู้จองตัดหน้าไปเมื่อสักครู่';
  static const String checkoutErrorPosterReservedUntilPrefix =
      'มีผู้จองโปสเตอร์นี้อยู่ถึง ';
  static const String checkoutErrorPosterReservedUntilSuffix =
      ' น. ลองใหม่หลังจากนั้นได้';
  static const String checkoutErrorPosterSoldOut = 'โปสเตอร์นี้ไม่ว่างแล้ว';
  static const String checkoutErrorReservationLimitExceededPrefix =
      'คุณมีรายการที่จองค้างอยู่ครบ ';
  static const String checkoutErrorReservationLimitExceededSuffix =
      ' รายการแล้ว ต้องรอให้รายการเดิมหมดเวลาก่อน';
  static const String checkoutErrorRateLimitedPrefix =
      'คุณกดจองถี่เกินไป กรุณารออีก ';
  static const String checkoutErrorRateLimitedSuffix = ' วินาที';

  // --- Checkout — reserve 409 `BUYER_HAS_LIVE_ORDER` (SCR-07 `ADR-0037`
  // Amendment 5 A5-D4, owner's wording from GATE 2) — the poster the buyer
  // is looking at already has a live order of their own. Composed by
  // [checkoutErrorBuyerHasLiveOrder] so the sentence never names an order
  // number it does not have. ---
  static const String checkoutErrorBuyerHasLiveOrderPrefix =
      'คุณสั่งซื้อใบนี้แล้ว (';
  static const String checkoutErrorBuyerHasLiveOrderSuffix = ') · รอชำระเงิน';
  static const String checkoutErrorBuyerHasLiveOrderNoNumber =
      'คุณสั่งซื้อใบนี้แล้ว · รอชำระเงิน';

  /// "คุณสั่งซื้อใบนี้แล้ว (PN-…) · รอชำระเงิน" — or the bracket-free
  /// [checkoutErrorBuyerHasLiveOrderNoNumber] when [orderNo] is `null`
  /// (`OrderException.orderNo` degrades to `null` on a missing or malformed
  /// `order_no` row; the sentence must not show empty parentheses then).
  static String checkoutErrorBuyerHasLiveOrder(String? orderNo) =>
      orderNo == null
      ? checkoutErrorBuyerHasLiveOrderNoNumber
      : '$checkoutErrorBuyerHasLiveOrderPrefix'
            '$orderNo'
            '$checkoutErrorBuyerHasLiveOrderSuffix';

  // --- Checkout — OrderCreated (SCR-07 `ADR-0037` A4-D1, owner's exact
  // wording — "ห้ามมีคำว่า 'สำเร็จ'" and "ห้ามข้อความที่สัญญาว่า 'ทางร้าน
  // จะติดต่อ'" both apply to every string in this block). ---
  static const String checkoutOrderCreatedTitle = 'บันทึกคำสั่งซื้อแล้ว';
  static const String checkoutOrderCreatedOrderNoPrefix = 'เลขที่คำสั่งซื้อ ';
  static const String checkoutOrderCreatedBadge = 'รอชำระเงิน';
  static const String checkoutOrderCreatedBodyLine1 =
      'โปสเตอร์ใบนี้ถูกกันไว้ให้คุณแล้ว กรุณาชำระเงินภายในเวลาที่กำหนด';
  static const String checkoutOrderCreatedBodyLine2 =
      'คำสั่งซื้อนี้ยังไม่มีผลจนกว่าจะชำระเงิน';
  static const String checkoutOrderCreatedHomeCta = 'กลับหน้าแรก';

  // --- Terms of sale (SCR-08 slice T, `ADR-0038`) ---
  //
  // 🔴 Owner-approved wording 2026-12-25 (`screens.yaml` SCR-08), used as
  // written: [checkoutTermsCheckboxLabel], [termsBetaBadge],
  // [checkoutErrorTermsVersionMismatch]. The rest ([checkoutTermsLinkText],
  // [checkoutTermsRequiredError], [termsPageTitle], [termsVersionLabelPrefix])
  // is new UI wording, reported to the owner at the hand-off — change it only
  // with them. The terms *body* is not here at all: it lives in
  // `features/terms/presentation/terms_content.dart`.
  static const String checkoutTermsCheckboxLabel =
      'ฉันอ่านและยอมรับเงื่อนไขการซื้อขาย';
  static const String termsBetaBadge = 'ฉบับทดลอง Closed Beta';
  static const String checkoutErrorTermsVersionMismatch =
      'เงื่อนไขการซื้อขายมีการปรับปรุง กรุณาอัปเดตแอปก่อนสั่งซื้อ';
  static const String checkoutTermsLinkText = 'อ่านเงื่อนไขการซื้อขาย';
  static const String checkoutTermsRequiredError =
      'กรุณาติ๊กยอมรับเงื่อนไขการซื้อขายก่อนสั่งซื้อ';
  static const String termsPageTitle = 'เงื่อนไขการซื้อขาย';
  static const String termsVersionLabelPrefix = 'ฉบับที่ ';

  // --- Privacy (SCR-07 `ADR-0020` D11, Amendment 5 A5-D1/A5-D2) ---
  //
  // 🔴 This block is `D11` **with exactly two bullet lines removed**
  // (TikTok · Omise — both false since `ADR-0029`) and nothing else
  // reworded. It is still a **draft**, not the legal-reviewed final text
  // (`BL-150` ④) — `A5-D2` requires the draft label to be visible on the
  // page itself, not only in this comment. Do not edit any wording here
  // without going through the owner first (root `CLAUDE.md` "เมื่อไหร่หยุด").
  static const String privacyDraftBadge = 'ฉบับร่าง — อยู่ระหว่างตรวจสอบ';
  static const String privacyPageTitle = 'ข้อมูลส่วนตัวของคุณ';
  static const String privacyControllerBody =
      'ผู้เก็บและดูแลข้อมูลนี้คือ FrameShine โดย ชโนทัย ดวงระหว้า';

  static const String privacyWhatWeCollectHeading = 'เราเก็บอะไร';
  static const String privacyWhatWeCollectBody1 =
      'เบอร์โทรหรืออีเมลที่คุณใช้เข้าสู่ระบบ · ชื่อผู้รับ ที่อยู่ '
      'และเบอร์โทรที่คุณกรอกตอนสั่งซื้อ';
  static const String privacyWhatWeCollectBody2 =
      'เราไม่เก็บเลขบัตรประชาชน และไม่เก็บข้อมูลบัตรเครดิต';

  static const String privacyWhyHeading = 'เก็บไปทำอะไร';
  static const String privacyWhyBody1 =
      'เพื่อส่งของให้ถึงคุณ ออกใบเสร็จ และติดต่อกลับเมื่อมีปัญหาเรื่องคำสั่งซื้อ';
  static const String privacyWhyBody2 =
      'เราเก็บเท่าที่จำเป็นต่อการซื้อขาย จึงไม่ได้ขอความยินยอมแยกอีกชั้น';

  static const String privacyRecipientsHeading = 'ส่งให้ใครบ้าง';
  static const String privacyRecipientFirebase =
      '‣ Firebase ของ Google — เบอร์โทรหรืออีเมล เพื่อยืนยันตัวตนตอนเข้าสู่ระบบ';
  static const String privacyRecipientGoogleDrive =
      '‣ Google Drive — ไฟล์ใบเสร็จที่มีชื่อคุณ ถูกสำรองไว้ในบัญชีของร้าน '
      '(ไม่มีที่อยู่ในใบเสร็จ)';
  static const String privacyNoSellingData = 'เราไม่ขายข้อมูลของคุณให้ใคร';

  static const String privacyRetentionHeading = 'เก็บนานแค่ไหน';
  static const String privacyRetentionShipping =
      '‣ ที่อยู่และเบอร์ที่ใช้จัดส่ง — ลบออกจากระบบภายใน 90 วัน'
      'หลังเรายืนยันว่าส่งถึงแล้ว';
  static const String privacyRetentionFinancial =
      '‣ ใบเสร็จและเอกสารการเงินที่มีชื่อคุณ — เก็บ 5 ปี ตามภาระทางบัญชีและภาษี '
      'ช่วงเวลานี้เราลบให้ไม่ได้แม้คุณจะขอ';
  static const String privacyRetentionAccount =
      '‣ เบอร์/อีเมลที่ใช้เข้าสู่ระบบ — เก็บไว้ตราบที่บัญชีของคุณยังอยู่';

  static const String privacyContactHeading =
      'อยากดูหรืออยากให้ลบ ติดต่อที่ไหน';
  static const String privacyContactBody1 =
      'ทักมาที่ LINE $supportLineId บอกเบอร์หรืออีเมลที่ใช้สั่งซื้อ';
  static const String privacyContactBody2 =
      'เราจะตอบกลับภายใน 30 วัน นับจากวันที่ได้รับคำขอ';
  static const String privacyContactBody3 =
      'ส่วนที่ลบไม่ได้ในช่วงนี้คือใบเสร็จและเอกสารการเงินตามที่บอกไว้ข้างบน';
}
