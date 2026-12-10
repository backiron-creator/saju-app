// 실제 서버에 붙여 API 계약을 확인한다. 서버를 띄우고 이렇게 돌린다:
//   LIVE_API=http://localhost:8000/api/v1 flutter test test/live_api_test.dart
// LIVE_API 가 없으면 건너뛴다(CI 기본).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saju_app/core/api.dart';
import 'package:saju_app/core/api_error.dart';
import 'package:saju_app/core/token_store.dart';
import 'package:saju_app/models/models.dart';

void main() {
  final base = Platform.environment['LIVE_API'];
  setUpAll(() => HttpOverrides.global = null); // flutter test 의 가짜 HTTP 를 끈다

  test('가입 → 프로필 → 사주 → 운세 4종 → 토큰 갱신', () async {
    final store = MemoryTokenStore();
    final api = Api(base!, store);
    final email = 'live${DateTime.now().microsecondsSinceEpoch}@example.com';

    // 14세 미만은 서버가 거절
    await expectLater(
      api.signup(email: email, password: 'password123', birthDate: DateTime.now().subtract(const Duration(days: 365 * 10)),
          terms: true, privacy: true, marketing: false, aiTransfer: false),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'UNDER_AGE')),
    );
    await api.signup(email: email, password: 'password123', birthDate: DateTime(1990, 1, 1),
        terms: true, privacy: true, marketing: false, aiTransfer: false);

    // 음력 한계
    final lunarOk = await api.createProfile(ProfileInput(nickname: '음력끝', relation: 'family', gender: 'female',
        calendarType: 'lunar', isLeapMonth: false, birthDate: '2050-11-18', birthTime: '09:00'));
    expect(lunarOk.calendarType, 'lunar');
    await expectLater(
      api.createProfile(ProfileInput(nickname: '넘침', relation: 'family', gender: 'female',
          calendarType: 'lunar', isLeapMonth: false, birthDate: '2050-11-19')),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_BIRTH')),
    );

    // 시간 모름 + 절입일
    final p = await api.createProfile(ProfileInput(nickname: '나', relation: 'self', gender: 'male',
        calendarType: 'solar', isLeapMonth: false, birthDate: '1990-05-06'));
    expect(p.hourUnknown, isTrue);
    final s = await api.saju(p.id);
    expect(s.ambiguity, isNotNull);
    expect(s.pillars.hour, isNull);

    for (final period in Period.values) {
      final f = await api.fortune(p.id, period, DateTime(2026, 12, 4));
      expect(f.sections, hasLength(5));
    }

    // access 토큰을 망가뜨려도 refresh 로 이어진다
    final t = (await store.read())!;
    await store.write(Tokens('broken', t.refresh));
    expect(await api.profiles(), hasLength(2));
    expect((await store.read())!.refresh, isNot(t.refresh));

    // 궁합: 두 프로필, 목록, 다시 보기, 같은 프로필끼리는 거절
    final c = await api.createCompatibility(p.id, lunarOk.id, 'family');
    expect(c.relationLabel, '가족');
    expect(c.score, inInclusiveRange(0, 100));
    expect(c.people.map((x) => x.nickname), ['나', '음력끝']);
    expect((await api.compatibilityList()).single.id, c.id);
    expect((await api.compatibility(c.id)).score, c.score);
    await expectLater(api.createCompatibility(p.id, p.id, 'lover'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'SAME_PROFILE')));

    // 보관함: 운세·궁합 저장 → 목록 → 다시 보기 → 삭제
    final sf = await api.saveFortune(p.id, Period.week, DateTime(2026, 12, 4));
    expect(sf.subtitle, '2026년 49주차');
    final sc = await api.saveCompatibility(c.id);
    expect((await api.savedList()).map((s) => s.id).toSet(), {sf.id, sc.id});
    expect((await api.saved(sf.id)).fortune!.days, hasLength(7));
    expect((await api.saved(sc.id)).compat!.score, c.score);
    await api.deleteSaved(sf.id);

    await api.deleteProfile(lunarOk.id);
    expect(await api.profiles(), hasLength(1));
    expect(await api.compatibilityList(), isEmpty);
    expect(await api.savedList(), isEmpty); // 궁합 저장본은 프로필과 함께 지워짐
    // 고객지원
    await api.faqs();
    final iq = await api.createInquiry('오류 신고', '제목', '내용');
    expect(iq.answered, isFalse);
    expect((await api.inquiries()).single.id, iq.id);
    expect((await api.inquiry(iq.id)).title, '제목');
    await api.deleteInquiry(iq.id);
    expect(await api.inquiries(), isEmpty);
    await api.notices();
    // 포인트(유료 잠금은 기본 꺼짐)
    final cat = await api.catalog();
    expect(cat.paywall, isFalse);
    expect(cat.products, isNotEmpty);
    final w = await api.wallet();
    expect(w.balance, cat.bonus['welcome']);
    expect(w.history.first.kind, 'welcome');
    await api.withdraw();
    expect(await store.read(), isNull);
  }, skip: base == null ? 'LIVE_API 없음' : false);
}
