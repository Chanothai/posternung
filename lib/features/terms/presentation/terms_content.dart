/// The Closed Beta terms of sale — the text the buyer reads **and** the
/// version number the app sends with `POST /orders` (`ADR-0038` D3/D4), in
/// one file so the two can only change together.
///
/// 🔴 **The body is the owner's, not ours** (`ADR-0035` A5-D3, `ADR-0038`
/// D4/D5): nobody writes, paraphrases or "fills in" the terms in this file
/// except by pasting the text the owner approved. [kTermsSections] holds the
/// text the owner approved (`beta-1`, `ADR-0038` Amendment 1) and
/// `test/features/terms/terms_content_test.dart` pins it by digest. No sample
/// text, no lorem ipsum, no TODO strings.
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

/// The terms text, in reading order — `docs/legal/terms-beta-1.md` in the
/// workspace, character for character (`ADR-0038` A1-D1).
const List<TermsSection> kTermsSections = <TermsSection>[
  TermsSection(
    heading: '1. ผู้ขายและการติดต่อ',
    body: ['ผู้ขายคือร้าน FrameShine ติดต่อได้ทาง LINE @frameshine'],
  ),
  TermsSection(
    heading: '2. การชำระเงิน',
    body: [
      'ผู้ซื้อโอนเงินเข้าบัญชีที่แสดงในแอปให้ตรงยอดและภายในเวลาที่กำหนด แล้วกด "ฉันโอนแล้ว" ร้านยืนยันการชำระเงินจากยอดที่เข้าบัญชีจริง ภายใน 1 วันทำการ',
    ],
  ),
  TermsSection(
    heading: '3. การจัดส่ง',
    body: [
      'ร้านจัดส่งภายใน 1–3 วันทำการ หลังยืนยันการชำระเงิน หากส่งไม่ทัน ร้านคืนเงินเต็มจำนวน',
    ],
  ),
  TermsSection(
    heading: '4. การยกเลิก',
    body: [
      'ยกเลิกได้ก่อนขนส่งมารับสินค้า โดยร้านคืนเงินเต็มจำนวน เมื่อสถานะเป็นจัดส่งแล้วจะยกเลิกไม่ได้',
    ],
  ),
  TermsSection(
    heading: '5. สินค้าเสียหายหรือสูญหายระหว่างขนส่ง',
    body: [
      'ร้านเป็นผู้รับผิดชอบ กรณีเสียหาย กรุณาถ่ายคลิปตั้งแต่ก่อนแกะพัสดุเป็นหลักฐาน',
    ],
  ),
  TermsSection(
    heading: '6. การแจ้งปัญหา',
    body: [
      'แจ้งได้ภายใน 7 วันหลังได้รับสินค้า ทาง LINE @frameshine หากสินค้าไม่ตรงกับรูป สภาพ หรือรายละเอียดที่ร้านระบุไว้ในแอป ผู้ซื้อส่งคืนให้ร้านตรวจสอบ แล้วร้านคืนเงินเต็มจำนวน โดยร้านออกค่าส่งคืน',
    ],
  ),
  TermsSection(
    heading: '7. การคืนเงิน',
    body: ['ร้านโอนเงินคืนภายใน 3 วัน หลังตกลงคืนเงิน'],
  ),
];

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
