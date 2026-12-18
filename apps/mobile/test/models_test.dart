import 'package:flutter_test/flutter_test.dart';
import 'package:saju_app/core/api_error.dart';
import 'package:saju_app/models/models.dart';
import 'package:saju_app/models/newyear.dart';

import 'helpers.dart';

void main() {
  test('프로필 목록: 시간 모름이면 시주가 비고 hour_unknown', () {
    final ps = fixtureList('profiles').map((e) => Profile.fromJson((e as Map).cast())).toList();
    expect(ps, hasLength(2));
    expect(ps[0].birthTime, '14:30');
    expect(ps[0].pillars!.hour, isNotNull);
    expect(ps[1].hourUnknown, isTrue);
    expect(ps[1].pillars!.hour, isNull);
  });

  test('사주 결과: 원국·오행·십성·지장간·대운', () {
    final r = SajuResult.fromJson(fixture('saju_known_time'));
    expect(r.pillars.year.ganzhi, '경오');
    expect(r.pillars.month.ganzhi, '신사');
    expect(r.pillars.day.ganzhi, '경진');
    expect(r.pillars.hour!.ganzhi, '계미');
    expect(r.elements.values.reduce((a, b) => a + b), 8);
    expect(r.tenGods['hour_stem'], isNotNull);
    expect(r.hiddenStems['day'], hasLength(3));
    expect(r.daeun!.items, hasLength(10));
    expect(r.ambiguity, isNull);
  });

  test('시간 모름 + 절입일: 두 후보가 함께 온다', () {
    final r = SajuResult.fromJson(fixture('saju_ambiguous'));
    final a = r.ambiguity!;
    expect(a.code, 'HOUR_UNKNOWN_ON_SOLAR_TERM_DAY');
    expect(a.termName, '입하');
    expect(a.before['month']!.ganzhi, '경진');
    expect(a.after['month']!.ganzhi, '신사');
    expect(r.pillars.month.ganzhi, a.after['month']!.ganzhi); // 정오 기준 = 절입 뒤
    expect(r.pillars.hour, isNull);
    expect(r.elements.values.reduce((a, b) => a + b), 6);
  });

  test('지금 대운: 시작 시각부터 10년씩', () {
    final d = SajuResult.fromJson(fixture('saju_known_time')).daeun!;
    expect(d.currentAt(d.startUtc.subtract(const Duration(days: 1))), isNull);
    expect(d.currentAt(d.startUtc)!.order, 1);
    expect(d.currentAt(DateTime.utc(2026, 12, 4))!.order, 3); // 1997.7 시작 → 2017.7~2027.7 은 3번째
  });

  test('운세 4종: 점수·등급·문장 없음(null)', () {
    for (final p in Period.values) {
      final f = Fortune.fromJson(fixture('fortune_${p.name}'));
      expect(f.period, p.name);
      expect(f.sections.take(5).map((s) => s.field), ['total', 'wealth', 'love', 'career', 'health']);
      if (p == Period.day) expect(f.sections.last.field, 'study'); // 2026-12-18 학업 추가
      for (final s in f.sections) {
        expect(s.score, inInclusiveRange(0, 100));
        expect(['상', '중', '하'], contains(s.grade));
      }
      expect(f.section('total')!.text, isNull);
      if (p == Period.week) {
        expect(f.days, hasLength(7));
        expect(f.ganzhi, isNull);
      } else {
        expect(f.ganzhi, isNotNull);
      }
    }
  });

  test('서버 오류 응답은 서버 문장을 그대로', () {
    final e = ApiException.fromBody(422, fixture('error_lunar_limit'));
    expect(e.code, 'INVALID_BIRTH');
    expect(errorText(e), contains('2050-11-18'));
  });

  test('프로필 입력: 시간 모름은 null, 양력이면 윤달 false', () {
    final j = ProfileInput(
      nickname: '나', relation: 'self', gender: 'male', calendarType: 'solar',
      isLeapMonth: true, birthDate: '1990-05-06',
    ).toJson();
    expect(j['birth_time'], isNull);
    expect(j.containsKey('birth_time'), isTrue);
    expect(j['is_leap_month'], isFalse);
  });

  test('궁합 결과: 점수·등급, 잘 맞는 점/주의할 점 나누기, 안내', () {
    final c = Compatibility.fromJson(fixture('compat_result'));
    expect(c.relationLabel, '가족');
    expect(c.score, 46);
    expect(c.grade, '중');
    expect(c.people.map((p) => p.animal), ['말', '말']);
    expect(c.strengths.map((i) => i.category), ['일간']);
    expect(c.cautions.map((i) => i.category), ['띠', '오행']);
    expect(c.notes.single, contains('6글자'));
    final l = fixtureList('compat_list').map((e) => CompatBrief.fromJson((e as Map).cast())).toList();
    expect(l.single.nicknames, ['나', '엄마']);
  });

  test('보관함: 목록과 저장본(운세·궁합 그대로)', () {
    final l = fixtureList('saved_list').map((e) => SavedBrief.fromJson((e as Map).cast())).toList();
    expect(l.map((s) => s.kind).toSet(), {'fortune', 'compat'});
    final f = SavedItem.fromJson(fixture('saved_fortune'));
    expect(f.brief.title, '나 · 주간 운세');
    expect(f.fortune!.days, hasLength(7));
    expect(f.compat, isNull);
    final c = SavedItem.fromJson(fixture('saved_compat'));
    expect(c.brief.subtitle, '가족 · 46점 중');
    expect(c.compat!.score, 46);
  });

  test('고객지원: FAQ, 내 문의(답변 있음/없음)', () {
    final f = fixtureList('faqs').map((e) => Faq.fromJson((e as Map).cast())).toList();
    expect(f.first.question, contains('태어난 시간'));
    final l = fixtureList('inquiries').map((e) => Inquiry.fromJson((e as Map).cast())).toList();
    expect(l.map((i) => i.answered), [true, false]);
    expect(l.first.answeredAt, isNotNull);
    expect(inquiryCategories, contains(l.last.category));
  });

  test('토정비결: 괘·나이·풀이·계절 4개', () {
    final t = Tojeong.fromJson(fixture('tojeong'));
    expect(t.gua.length, 3);
    expect(t.year, 2027);
    expect(t.seasons.map((s) => s.label), ['봄', '여름', '가을', '겨울']);
    expect(t.summary.length, 2);
    expect(t.basis['taese'], '정미');
  });

  test('띠·별자리: 12칸씩, 게시 전 문장은 null, 생일로 별자리', () {
    final z = Zodiac.fromJson(fixture('zodiac'));
    expect(z.tti.length, 12);
    expect(z.stars.length, 12);
    expect(z.tti.last.name, '돼지띠');
    expect(z.tti.last.text, isNull);
    expect(starSignOf(DateTime(1990, 5, 15)), 'taurus');
    expect(starSignOf(DateTime(1990, 1, 5)), 'capricorn');
    expect(starSignOf(DateTime(1990, 12, 25)), 'capricorn');
    expect(starSignOf(DateTime(1990, 3, 20)), 'pisces');
    expect(starSignOf(DateTime(1990, 3, 21)), 'aries');
  });

  test('타로: 오늘 한 장, 세 장은 과거·현재·미래', () {
    final t = TarotResult.fromJson(fixture('tarot_today'));
    expect(t.kind, 'today');
    expect(t.cards.single.text, isNotNull);
    final three = TarotResult.fromJson(fixture('tarot_three'));
    expect(three.cards.map((c) => c.positionLabel), ['과거', '현재', '미래']);
  });

  test('신년운세 요약: 가장 좋은 것·주의할 것·올해의 조언', () {
    final d = NewYearDeep.fromJson(fixture('newyear'));
    expect(d.best, isNotNull);
    expect(d.caution, isNotNull);
    expect(d.best!.score, greaterThanOrEqualTo(d.caution!.score));
    expect(d.best!.text, isNotNull);
    expect(d.advice, isNotNull);
  });
}
