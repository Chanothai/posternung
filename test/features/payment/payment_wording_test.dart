// The owner approved this wording on 2026-12-25 (`docs/screens.yaml` SCR-08,
// "ถ้อยคำที่เจ้าของอนุมัติ — ใช้ตรงตัว"). Each literal below is a copy of the
// registry line, typed here, not derived from `AppStrings` — so editing a
// constant (a typo, a "tidy-up", a dropped separator) fails here instead of
// shipping a sentence nobody approved.

import 'package:flutter_test/flutter_test.dart';
import 'package:posternung/core/strings/app_strings.dart';

void main() {
  test(
    'the six approved sentences this slice shows, character for character',
    () {
      expect(
        AppStrings.paymentHeldNotice,
        'โปสเตอร์ใบนี้ถูกกันไว้ให้คุณแล้ว กรุณาชำระเงินภายในเวลาที่กำหนด',
      );
      expect(
        AppStrings.paymentOrderNoHint,
        'กรุณาใส่เลขนี้ในบันทึกช่วยจำตอนโอน',
      );
      expect(AppStrings.paymentAmountHint, 'กรุณาโอนให้ตรงยอดนี้');
      expect(
        AppStrings.paymentOverdueNotice,
        'หมดเวลาชำระแล้ว กรุณาอย่าโอนเงิน · '
        'หากโอนไปแล้ว กด "ฉันโอนแล้ว" หรือติดต่อ LINE @frameshine',
      );
      expect(
        AppStrings.paymentNotConfiguredNotice,
        'ยังไม่พร้อมรับชำระเงิน กรุณาติดต่อร้าน',
      );
      expect(
        AppStrings.paymentReviewNotice,
        'โปสเตอร์ใบนี้ยังถูกกันไว้ให้คุณระหว่างรอตรวจสอบ · '
        'ส่งสลิปให้ร้านได้ทาง LINE @frameshine',
      );
    },
  );

  test('the LINE account in every sentence is the one account of the shop', () {
    expect(AppStrings.supportLineId, '@frameshine');
  });

  test('the "checking" sentence is the owner\'s wording (approved at GATE 2, '
      '`ADR-0035` A12-D6)', () {
    expect(
      AppStrings.paymentCheckingNotice,
      'กำลังตรวจสอบสถานะการชำระเงิน กรุณาอย่าเพิ่งโอนเงิน',
    );
  });

  test('C2: the owner-approved claim wording, character for character '
      '(the button, and the 429 sentence)', () {
    expect(AppStrings.paymentClaimCta, 'ฉันโอนแล้ว');
    expect(AppStrings.paymentClaimRateLimited, 'คุณกดถี่เกินไป กรุณารอสักครู่');
  });

  test('the entry button and the after-order sentence, character for '
      'character (and the old "next release" line is gone)', () {
    expect(AppStrings.paymentEntryCta, 'ไปชำระเงิน');
    expect(
      AppStrings.checkoutOrderCreatedBodyLine1,
      'โปสเตอร์ใบนี้ถูกกันไว้ให้คุณแล้ว กรุณาชำระเงินภายในเวลาที่กำหนด',
    );
    expect(
      AppStrings.checkoutOrderCreatedBodyLine1,
      isNot(contains('รุ่นถัดไป')),
    );
  });

  test('the overdue sentence names the button by its exact label', () {
    expect(
      AppStrings.paymentOverdueNotice,
      contains('กด "${AppStrings.paymentClaimCta}"'),
    );
  });

  test('no sentence on this page promises that the shop will get in touch '
      '(AC-9 wording rule) — the only new, unapproved sentence included', () {
    for (final text in [
      AppStrings.paymentClaimFailed,
      AppStrings.paymentClaimRateLimited,
      AppStrings.paymentCheckingNotice,
      AppStrings.paymentReviewNotice,
      AppStrings.paymentOverdueNotice,
    ]) {
      expect(text, isNot(contains('จะติดต่อ')));
      expect(text, isNot(contains('ติดต่อกลับ')));
    }
  });
}
