// 서버 응답 모델. 서버 스키마(server/app/schemas.py)와 엔진 결과 JSON 을 그대로 옮긴다.
// 앱은 계산하지 않고 서버가 준 값만 보여 준다.

import 'billing.dart';

export 'billing.dart';

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) =>
    v == null ? const [] : (v as List).map(_m).toList();
List<String> _sl(Object? v) => v == null ? const [] : (v as List).cast<String>().toList();

class Pillar {
  const Pillar(this.stem, this.branch);
  final String stem; // 천간 한글 (예: 경)
  final String branch; // 지지 한글 (예: 오)
  String get ganzhi => '$stem$branch';

  static Pillar? fromJson(Object? j) =>
      j == null ? null : Pillar(_m(j)['stem'] as String, _m(j)['branch'] as String);
}

class Pillars {
  const Pillars({required this.year, required this.month, required this.day, this.hour});
  final Pillar year, month, day;
  final Pillar? hour; // 시간 모름이면 null

  factory Pillars.fromJson(Map<String, dynamic> j) => Pillars(
        year: Pillar.fromJson(j['year'])!,
        month: Pillar.fromJson(j['month'])!,
        day: Pillar.fromJson(j['day'])!,
        hour: Pillar.fromJson(j['hour']),
      );
}

class Profile {
  Profile({
    required this.id,
    required this.nickname,
    required this.relation,
    required this.gender,
    required this.calendarType,
    required this.isLeapMonth,
    required this.birthDate,
    required this.birthTime,
    required this.hourUnknown,
    this.pillars,
  });

  final String id, nickname, relation, gender, calendarType;
  final bool isLeapMonth, hourUnknown;
  final String birthDate; // YYYY-MM-DD (음력이면 음력 날짜)
  final String? birthTime; // HH:MM
  final Pillars? pillars;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        nickname: j['nickname'] as String,
        relation: j['relation'] as String,
        gender: j['gender'] as String,
        calendarType: j['calendar_type'] as String,
        isLeapMonth: j['is_leap_month'] as bool? ?? false,
        birthDate: j['birth_date'] as String,
        birthTime: j['birth_time'] as String?,
        hourUnknown: j['hour_unknown'] as bool? ?? j['birth_time'] == null,
        pillars: j['pillars'] == null ? null : Pillars.fromJson(_m(j['pillars'])),
      );
}

/// 프로필 저장 요청(POST /profiles, PATCH /profiles/{id})
class ProfileInput {
  ProfileInput({
    required this.nickname,
    required this.relation,
    required this.gender,
    required this.calendarType,
    required this.isLeapMonth,
    required this.birthDate,
    this.birthTime,
  });

  final String nickname, relation, gender, calendarType, birthDate;
  final bool isLeapMonth;
  final String? birthTime;

  Map<String, dynamic> toJson() => {
        'nickname': nickname,
        'relation': relation,
        'gender': gender,
        'calendar_type': calendarType,
        'is_leap_month': calendarType == 'lunar' && isLeapMonth,
        'birth_date': birthDate,
        'birth_time': birthTime, // null 이면 '시간 모름'
      };
}

class HiddenStem {
  const HiddenStem(this.stem, this.role, this.tenGod, this.days);
  final String stem, role, tenGod;
  final int days;
}

class DaeunItem {
  const DaeunItem(this.order, this.age, this.pillar, this.stemTenGod);
  final int order, age;
  final Pillar pillar;
  final String stemTenGod;
}

class Daeun {
  const Daeun(this.direction, this.startAge, this.startUtc, this.items);
  final String direction; // forward | backward
  final int startAge;
  final DateTime startUtc;
  final List<DaeunItem> items;

  /// 지금 지나고 있는 대운. 시작 시각(start_utc)부터 10년씩 끊어 본다.
  DaeunItem? currentAt(DateTime now) {
    DaeunItem? cur;
    for (final it in items) {
      final from = DateTime.utc(startUtc.year + 10 * (it.order - 1), startUtc.month, startUtc.day,
          startUtc.hour, startUtc.minute);
      if (!now.isBefore(from)) cur = it;
    }
    return cur;
  }
}

/// 시간 모름 + 절입일: 월주(경우에 따라 연주)가 두 가지
class Ambiguity {
  const Ambiguity({
    required this.code,
    required this.fields,
    required this.termName,
    required this.termUtc,
    required this.before,
    required this.after,
    required this.chosen,
    required this.message,
  });

  final String code;
  final List<String> fields; // 'month' 또는 'year','month'
  final String termName;
  final DateTime termUtc;
  final Map<String, Pillar> before, after; // year, month
  final String chosen; // noon
  final String message;

  static Map<String, Pillar> _ps(Object? j) =>
      _m(j).map((k, v) => MapEntry(k, Pillar.fromJson(v)!));

  factory Ambiguity.fromJson(Map<String, dynamic> j) => Ambiguity(
        code: j['code'] as String,
        fields: (j['fields'] as List).cast<String>(),
        termName: _m(j['term'])['name'] as String,
        termUtc: DateTime.parse(_m(j['term'])['utc'] as String),
        before: _ps(j['before']),
        after: _ps(j['after']),
        chosen: j['chosen'] as String? ?? 'noon',
        message: j['message'] as String? ?? '',
      );
}

class SajuResult {
  SajuResult({
    required this.calcVersion,
    required this.pillars,
    required this.solarDate,
    required this.hourUnknown,
    required this.dayMasterStem,
    required this.dayMasterElement,
    required this.elements,
    required this.tenGods,
    required this.hiddenStems,
    required this.daeun,
    required this.ambiguity,
    required this.notes,
    required this.termCurrent,
  });

  final String calcVersion;
  final Pillars pillars;
  final String solarDate;
  final bool hourUnknown;
  final String dayMasterStem, dayMasterElement;
  final Map<String, int> elements; // wood fire earth metal water
  final Map<String, String> tenGods; // year_stem, year_branch, ... (시간 모름이면 hour_* 없음)
  final Map<String, List<HiddenStem>> hiddenStems; // year month day (hour)
  final Daeun? daeun;
  final Ambiguity? ambiguity;
  final List<String> notes;
  final String? termCurrent;

  factory SajuResult.fromJson(Map<String, dynamic> outer) {
    final r = _m(outer['result']);
    final dm = _m(r['day_master']);
    final d = r['daeun'] == null ? null : _m(r['daeun']);
    return SajuResult(
      calcVersion: outer['calc_version'] as String? ?? r['calc_version'] as String,
      pillars: Pillars.fromJson(_m(r['pillars'])),
      solarDate: _m(r['dates'])['solar'] as String,
      hourUnknown: _m(r['input'])['hour_unknown'] as bool? ?? false,
      dayMasterStem: dm['stem'] as String,
      dayMasterElement: dm['element'] as String,
      elements: _m(r['elements']).map((k, v) => MapEntry(k, (v as num).toInt())),
      tenGods: _m(r['ten_gods']).map((k, v) => MapEntry(k, v as String)),
      hiddenStems: _m(r['hidden_stems']).map((k, v) => MapEntry(
          k,
          _l(v)
              .map((h) => HiddenStem(h['stem'] as String, h['role'] as String,
                  h['ten_god'] as String, (h['days'] as num).toInt()))
              .toList())),
      daeun: d == null
          ? null
          : Daeun(
              d['direction'] as String,
              (d['start_age'] as num).toInt(),
              DateTime.parse(d['start_utc'] as String),
              _l(d['list'])
                  .map((x) => DaeunItem((x['order'] as num).toInt(), (x['age'] as num).toInt(),
                      Pillar(x['stem'] as String, x['branch'] as String), x['stem_ten_god'] as String))
                  .toList()),
      ambiguity: r['ambiguity'] == null ? null : Ambiguity.fromJson(_m(r['ambiguity'])),
      notes: ((r['notes'] as List?) ?? const []).map((e) => '$e').toList(),
      termCurrent: r['solar_term'] == null ? null : _m(_m(r['solar_term'])['current'])['name'] as String?,
    );
  }
}

enum Period { day, week, month, year }

extension PeriodLabel on Period {
  String get label => const {
        Period.day: '오늘',
        Period.week: '주간',
        Period.month: '월간',
        Period.year: '신년',
      }[this]!;
}

class FortuneSection {
  const FortuneSection(this.field, this.label, this.score, this.grade, this.contentKey, this.text);
  final String field, label, grade, contentKey; // grade: 상 중 하
  final int score;
  final String? text; // 검수된 문장이 아직 없으면 null
}

class FortuneDay {
  const FortuneDay(this.date, this.ganzhi, this.tenGod, this.total);
  final DateTime date;
  final String ganzhi, tenGod;
  final int total;
}

/// 신년운세의 달별 흐름(양력 1~12월)
class FortuneMonth {
  const FortuneMonth(this.month, this.ganzhi, this.tenGod, this.total, this.grade, this.text);
  final int month, total;
  final String ganzhi, tenGod, grade;
  final String? text;
}

class Fortune {
  Fortune({
    required this.period,
    required this.periodKey,
    required this.ganzhi,
    required this.tenGod,
    required this.interactions,
    required this.days,
    required this.sections,
    required this.disclaimer,
    this.theme,
    this.months = const [],
    this.lucky,
    this.rest,
    this.line,
    this.acts = const [],
    this.times = const [],
    this.around = const [],
  });

  final String period, periodKey, tenGod, disclaimer;
  final String? ganzhi;
  final List<Map<String, dynamic>> interactions; // {relation, with, branch}
  final List<FortuneDay> days; // 주간만
  final List<FortuneSection> sections;
  final String? theme; // 신년운세만: 한 해 주제 문장
  final List<FortuneMonth> months; // 신년운세만
  final Lucky? lucky; // 오늘의 운세만
  final RestPick? rest; // 오늘의 운세만: 오늘의 쉼표(맛집·여행·운동·독서·영화 추천)
  // 오늘의 운세 보고서: 한줄 운세, 밀 것·쉴 것·피할 것, 시간대(오전·오후·밤), 그제~모레 총운
  final String? line;
  final List<FortuneAct> acts;
  final List<FortuneTime> times;
  final List<FortuneAround> around;

  FortuneSection? section(String field) {
    for (final s in sections) {
      if (s.field == field) return s;
    }
    return null;
  }

  factory Fortune.fromJson(Map<String, dynamic> j) => Fortune(
        period: j['period'] as String,
        periodKey: j['period_key'] as String,
        ganzhi: j['ganzhi'] as String?,
        tenGod: j['ten_god'] as String,
        interactions: _l(j['interactions']),
        days: _l(j['days'])
            .map((d) => FortuneDay(DateTime.parse(d['date'] as String), d['ganzhi'] as String,
                d['ten_god'] as String, (d['total'] as num).toInt()))
            .toList(),
        sections: _l(j['sections'])
            .map((s) => FortuneSection(s['field'] as String, s['label'] as String,
                (s['score'] as num).toInt(), s['grade'] as String, s['content_key'] as String,
                s['text'] as String?))
            .toList(),
        disclaimer: j['disclaimer'] as String? ?? '운세는 참고용이며 전문 상담을 대신하지 않습니다.',
        theme: j['theme'] as String?,
        months: _l(j['months'])
            .map((m) => FortuneMonth((m['month'] as num).toInt(), m['ganzhi'] as String, m['ten_god'] as String,
                (m['total'] as num).toInt(), m['grade'] as String, m['text'] as String?))
            .toList(),
        lucky: j['lucky'] == null ? null : Lucky.fromJson(_m(j['lucky'])),
        rest: j['rest'] == null ? null : RestPick.fromJson(_m(j['rest'])),
        line: j['line'] as String?,
        acts: _l(j['acts'] ?? const [])
            .map((a) => FortuneAct(a['kind'] as String, a['label'] as String, a['text'] as String?))
            .toList(),
        times: _l(j['times'] ?? const [])
            .map((t) => FortuneTime(t['slot'] as String, t['label'] as String, t['hours'] as String,
                (t['score'] as num).toInt(), t['grade'] as String, t['text'] as String?))
            .toList(),
        around: _l(j['around'] ?? const [])
            .map((a) => FortuneAround(DateTime.parse(a['date'] as String), (a['offset'] as num).toInt(),
                (a['total'] as num).toInt()))
            .toList(),
      );
}

class FortuneAct {
  const FortuneAct(this.kind, this.label, this.text);
  final String kind, label; // push·rest·avoid
  final String? text;
}

class FortuneTime {
  const FortuneTime(this.slot, this.label, this.hours, this.score, this.grade, this.text);
  final String slot, label, hours, grade;
  final int score;
  final String? text;
}

class FortuneAround {
  const FortuneAround(this.date, this.offset, this.total);
  final DateTime date;
  final int offset, total;
}

/// 오늘의 쉼표: 오늘 기분에 맞춘 추천. 링크 주소는 서버(운영자 웹 설정)가 만든다.
class RestPick {
  const RestPick(this.mood, this.title, this.headline, this.rest, this.items, this.sponsoredNote);
  final String mood, title, headline;
  final bool rest;
  final List<RestItem> items;
  final String? sponsoredNote;

  factory RestPick.fromJson(Map<String, dynamic> j) => RestPick(
        j['mood'] as String,
        j['title'] as String,
        j['headline'] as String,
        j['rest'] as bool? ?? false,
        _l(j['items']).map(RestItem.fromJson).toList(),
        j['sponsored_note'] as String?,
      );
}

class RestItem {
  const RestItem(this.kind, this.title, this.pick, this.why, this.links);
  final String kind, title, pick, why;
  final List<RestLink> links;

  factory RestItem.fromJson(Map<String, dynamic> j) => RestItem(
        j['kind'] as String,
        j['title'] as String,
        j['pick'] as String,
        j['why'] as String,
        _l(j['links'])
            .map((l) => RestLink(l['label'] as String, l['url'] as String, l['sponsored'] as bool? ?? false))
            .toList(),
      );
}

class RestLink {
  const RestLink(this.label, this.url, this.sponsored);
  final String label, url;
  final bool sponsored;
}

/// 오늘의 행운: 오늘 채우면 좋은 오행과 그에 맞는 색·숫자·방향·물건, 한 줄 팁과 행운템 쇼핑 링크
class Lucky {
  const Lucky(this.elementKo, this.color, this.number, this.direction, this.item, this.reason,
      {this.tip, this.shop = const [], this.food, this.outfit});
  final String elementKo, color, direction, item, reason;
  final int number;
  final String? tip, food, outfit;
  final List<RestLink> shop;

  factory Lucky.fromJson(Map<String, dynamic> j) => Lucky(j['element_ko'] as String, j['color'] as String,
      (j['number'] as num).toInt(), j['direction'] as String, j['item'] as String, j['reason'] as String,
      tip: j['tip'] as String?,
      food: j['food'] as String?,
      outfit: j['outfit'] as String?,
      shop: _l(j['shop'] ?? const [])
          .map((l) => RestLink(l['label'] as String, l['url'] as String, l['sponsored'] as bool? ?? false))
          .toList());
}

class Notice {
  const Notice(this.id, this.title, this.body, this.pinned, this.createdAt);
  final int id;
  final String title, body;
  final bool pinned;
  final DateTime createdAt;

  factory Notice.fromJson(Map<String, dynamic> j) => Notice((j['id'] as num).toInt(),
      j['title'] as String, j['body'] as String, j['pinned'] as bool? ?? false,
      DateTime.parse(j['created_at'] as String));
}

/// 궁합 관계 유형(서버 compatibility_rules.json 의 relation_types 와 같은 순서)
const compatRelationKo = {
  'lover': '연인',
  'spouse': '부부',
  'family': '가족',
  'friend': '친구',
  'business': '사업 파트너',
};

class CompatPerson {
  const CompatPerson(this.nickname, this.dayStem, this.dayElement, this.animal, this.hourUnknown);
  final String nickname, dayStem, dayElement, animal;
  final bool hourUnknown;
}

class CompatItem {
  const CompatItem(this.category, this.good, this.points, this.title, this.text);
  final String category, title, text; // category: 일간 일지 띠 오행
  final bool good;
  final double points;
}

class Compatibility {
  Compatibility({
    required this.id,
    required this.relationType,
    required this.relationLabel,
    required this.score,
    required this.grade,
    required this.summary,
    required this.people,
    required this.items,
    required this.notes,
    required this.basis,
    required this.disclaimer,
    this.lock,
  });

  final String id, relationType, relationLabel, grade, summary, basis, disclaimer;

  /// 유료 잠금이면 자세한 항목(items·notes)이 비어 오고 잠금 정보가 온다
  final LockInfo? lock;
  final int score;
  final List<CompatPerson> people;
  final List<CompatItem> items;
  final List<String> notes;

  List<CompatItem> get strengths => items.where((i) => i.good).toList();
  List<CompatItem> get cautions => items.where((i) => !i.good).toList();

  factory Compatibility.fromJson(Map<String, dynamic> j) => Compatibility(
        id: j['id'] as String,
        relationType: j['relation_type'] as String,
        relationLabel: j['relation_label'] as String,
        score: (j['score'] as num).toInt(),
        grade: j['grade'] as String,
        summary: j['summary'] as String,
        people: _l(j['people'])
            .map((p) => CompatPerson(p['nickname'] as String, p['day_stem'] as String,
                p['day_element'] as String, p['animal'] as String, p['hour_unknown'] as bool? ?? false))
            .toList(),
        items: _l(j['items'])
            .map((i) => CompatItem(i['category'] as String, i['effect'] == 'good', (i['points'] as num).toDouble(),
                i['title'] as String, i['text'] as String))
            .toList(),
        notes: ((j['notes'] as List?) ?? const []).cast<String>(),
        basis: j['basis'] as String? ?? '',
        lock: LockInfo.tryParse(j['lock']),
        disclaimer: j['disclaimer'] as String? ?? '운세는 참고용이며 전문 상담을 대신하지 않습니다.',
      );
}

class CompatBrief {
  const CompatBrief(this.id, this.nicknames, this.relationLabel, this.score, this.grade);
  final String id, relationLabel, grade;
  final List<String> nicknames;
  final int score;

  factory CompatBrief.fromJson(Map<String, dynamic> j) => CompatBrief(
        j['id'] as String,
        (j['nicknames'] as List).cast<String>(),
        j['relation_label'] as String,
        (j['score'] as num).toInt(),
        j['grade'] as String,
      );
}

/// 보관함 항목. snapshot 은 저장 당시 운세(Fortune) 또는 궁합(Compatibility) 응답 그대로다.
class SavedBrief {
  const SavedBrief(this.id, this.kind, this.title, this.subtitle, this.createdAt);
  final String id, kind, title, subtitle; // kind: fortune | compat
  final DateTime createdAt;

  factory SavedBrief.fromJson(Map<String, dynamic> j) => SavedBrief(j['id'] as String, j['kind'] as String,
      j['title'] as String, j['subtitle'] as String, DateTime.parse(j['created_at'] as String).toLocal());
}

class SavedItem {
  SavedItem(this.brief, this.fortune, this.compat);
  final SavedBrief brief;
  final Fortune? fortune;
  final Compatibility? compat;

  factory SavedItem.fromJson(Map<String, dynamic> j) {
    final snap = _m(j['snapshot']);
    final kind = j['kind'] as String;
    return SavedItem(
      SavedBrief.fromJson(j),
      kind == 'fortune' ? Fortune.fromJson(snap) : null,
      kind == 'compat' ? Compatibility.fromJson(snap) : null,
    );
  }
}

class Faq {
  const Faq(this.id, this.category, this.question, this.answer);
  final int id;
  final String category, question, answer;

  factory Faq.fromJson(Map<String, dynamic> j) => Faq((j['id'] as num).toInt(), j['category'] as String,
      j['question'] as String, j['answer'] as String);
}

/// 약관·방침 문서(서버 /legal/{kind}). body 는 #·-·1.·| 정도만 쓰는 마크다운.
class LegalDoc {
  const LegalDoc(this.kind, this.title, this.version, this.body);
  final String kind, title, body;
  final String? version;

  factory LegalDoc.fromJson(Map<String, dynamic> j) =>
      LegalDoc(j['kind'] as String, j['title'] as String, j['version'] as String?, j['body'] as String);
}

/// 1:1 문의 분류(서버 SupportCategory 와 같게)
const inquiryCategories = ['계정', '사주·운세', '궁합', '보관함', '오류 신고', '기타'];

class Inquiry {
  const Inquiry(this.id, this.category, this.title, this.body, this.answer, this.answeredAt, this.createdAt);
  final int id;
  final String category, title, body;
  final String? answer;
  final DateTime? answeredAt;
  final DateTime createdAt;
  bool get answered => answer != null;

  factory Inquiry.fromJson(Map<String, dynamic> j) => Inquiry(
        (j['id'] as num).toInt(),
        j['category'] as String,
        j['title'] as String,
        j['body'] as String,
        j['answer'] as String?,
        j['answered_at'] == null ? null : DateTime.parse(j['answered_at'] as String).toLocal(),
        DateTime.parse(j['created_at'] as String).toLocal(),
      );
}

/// 토정비결: 144괘 중 하나와 새로 쓴 풀이
class Tojeong {
  const Tojeong({
    required this.year,
    required this.age,
    required this.gua,
    required this.trigramName,
    required this.trigramImage,
    required this.basis,
    required this.notes,
    required this.summary,
    required this.seasons,
    this.fields = const [],
    required this.notice,
    required this.disclaimer,
  });

  final int year, age;
  final List<TojeongField> fields; // 분야별 풀이(재물·직장·애정·건강·가정)
  final String gua, trigramName, trigramImage, notice, disclaimer;
  final Map<String, dynamic> basis;
  final List<String> notes;
  final List<String?> summary; // [한 해 바탕, 마무리] 게시 전이면 null
  final List<TojeongSeason> seasons;

  factory Tojeong.fromJson(Map<String, dynamic> j) => Tojeong(
        year: (j['year'] as num).toInt(),
        age: (j['age'] as num).toInt(),
        gua: j['gua'] as String,
        trigramName: (j['trigram'] as Map)['name'] as String,
        trigramImage: (j['trigram'] as Map)['image'] as String,
        basis: (j['basis'] as Map).cast<String, dynamic>(),
        notes: [for (final n in (j['notes'] as List? ?? [])) n as String],
        summary: [for (final s in (j['summary'] as List? ?? [])) s as String?],
        seasons: _l(j['seasons']).map(TojeongSeason.fromJson).toList(),
        fields: [
          for (final f in _l(j['fields'])) TojeongField(f['field'] as String, f['text'] as String?),
        ],
        notice: j['notice'] as String? ?? '',
        disclaimer: j['disclaimer'] as String? ?? '운세는 참고용이며 전문 상담을 대신하지 않습니다.',
      );
}

class TojeongSeason {
  const TojeongSeason(this.label, this.months, this.text, {this.relText, this.tipText, this.monthList = const []});
  final String label, months;
  final String? text, relText, tipText;
  final List<TojeongMonth> monthList; // 그 계절의 음력 세 달

  factory TojeongSeason.fromJson(Map<String, dynamic> s) => TojeongSeason(
        s['label'] as String,
        s['months'] as String,
        s['text'] as String?,
        relText: s['rel_text'] as String?,
        tipText: s['tip_text'] as String?,
        monthList: [
          for (final m in _l(s['month_list']))
            TojeongMonth((m['month'] as num).toInt(), (m['score'] as num).toInt(), m['grade'] as String,
                m['text'] as String?),
        ],
      );
}

class TojeongMonth {
  const TojeongMonth(this.month, this.score, this.grade, this.text);
  final int month, score;
  final String grade;
  final String? text;
}

class TojeongField {
  const TojeongField(this.field, this.text);
  final String field;
  final String? text;
}

/// 오늘의 띠·별자리 운세(모두에게 같은 12칸씩)
class Zodiac {
  const Zodiac(this.date, this.dayGanzhi, this.moonSign, this.tti, this.stars, this.notice, this.disclaimer);
  final String date, dayGanzhi, moonSign, notice, disclaimer;
  final List<ZodiacItem> tti, stars;

  factory Zodiac.fromJson(Map<String, dynamic> j) => Zodiac(
        j['date'] as String,
        j['day_ganzhi'] as String,
        j['moon_sign'] as String,
        _l(j['tti'])
            .map((t) => ZodiacItem(t['branch'] as String, '${t['animal']}띠', t['grade'] as String, t['text'] as String?))
            .toList(),
        _l(j['stars'])
            .map((s) => ZodiacItem(s['sign'] as String, s['name'] as String, s['grade'] as String, s['text'] as String?))
            .toList(),
        j['notice'] as String? ?? '',
        j['disclaimer'] as String? ?? '운세는 참고용이며 전문 상담을 대신하지 않습니다.',
      );
}

class ZodiacItem {
  const ZodiacItem(this.code, this.name, this.grade, this.text);
  final String code; // 띠: 지지 한글(자…해), 별자리: aries…pisces
  final String name, grade;
  final String? text;
}

/// 양력 생일 → 별자리 코드. 서버 services/zodiac.py SIGNS 와 같은 구간.
String starSignOf(DateTime birth) {
  const starts = [
    ('capricorn', 1, 1), ('aquarius', 1, 20), ('pisces', 2, 19), ('aries', 3, 21), ('taurus', 4, 20),
    ('gemini', 5, 21), ('cancer', 6, 22), ('leo', 7, 23), ('virgo', 8, 23), ('libra', 9, 24),
    ('scorpio', 10, 23), ('sagittarius', 11, 23), ('capricorn', 12, 22),
  ];
  var sign = 'capricorn';
  for (final (code, m, d) in starts) {
    if (birth.month > m || (birth.month == m && birth.day >= d)) sign = code;
  }
  return sign;
}

/// 타로 카드 한 장(그림은 앱이 그림)
class TarotCard {
  const TarotCard({
    required this.code,
    required this.name,
    required this.arcana,
    required this.suit,
    required this.number,
    required this.reversed,
    required this.text,
    this.topicText,
    this.keywords = const [],
    this.symbol,
    this.score,
    this.position,
    this.positionLabel,
    this.positionDesc,
  });
  final String code, name, arcana;
  final String? suit, text, topicText, symbol, position, positionLabel, positionDesc;
  final int number;
  final int? score;
  final bool reversed;
  final List<String> keywords;

  /// 제목: "현재 · 태양 (역방향)"
  String get title => [if (positionLabel != null) '$positionLabel · ', name, reversed ? ' (역방향)' : ''].join();

  factory TarotCard.fromJson(Map<String, dynamic> j) => TarotCard(
        code: j['code'] as String,
        name: j['name'] as String,
        arcana: j['arcana'] as String,
        suit: j['suit'] as String?,
        number: (j['number'] as num).toInt(),
        reversed: j['reversed'] as bool? ?? false,
        text: j['text'] as String?,
        topicText: j['topic_text'] as String?,
        keywords: _sl(j['keywords']),
        symbol: j['symbol'] as String?,
        score: (j['score'] as num?)?.toInt(),
        position: j['position'] as String?,
        positionLabel: j['position_label'] as String?,
        positionDesc: j['position_desc'] as String?,
      );
}

/// 타로 결과: 오늘의 카드, 또는 뽑기(세 장·예/아니오·두 갈래 선택·켈틱 크로스)
class TarotResult {
  const TarotResult(this.kind, this.cards, this.notice, this.disclaimer,
      {this.date = '',
      this.topic = 'general',
      this.topicLabel = '종합',
      this.spreadLabel,
      this.question,
      this.summary,
      this.answer,
      this.raw = const {}});
  final String kind, notice, disclaimer, date, topic, topicLabel;
  final String? spreadLabel, question;
  final List<TarotCard> cards;
  final TarotSummary? summary;
  final TarotAnswer? answer;

  /// 서버가 준 그대로(내 타로 기록에 보관)
  final Map<String, dynamic> raw;

  factory TarotResult.fromJson(Map<String, dynamic> j) => TarotResult(
        j['kind'] as String,
        _l(j['cards']).map(TarotCard.fromJson).toList(),
        j['notice'] as String? ?? '',
        j['disclaimer'] as String? ?? '운세는 참고용이며 전문 상담을 대신하지 않습니다.',
        date: j['date'] as String? ?? '',
        topic: j['topic'] as String? ?? 'general',
        topicLabel: j['topic_label'] as String? ?? '종합',
        spreadLabel: j['spread_label'] as String?,
        question: j['question'] as String?,
        summary: j['summary'] is Map ? TarotSummary.fromJson((j['summary'] as Map).cast()) : null,
        answer: j['answer'] is Map ? TarotAnswer.fromJson((j['answer'] as Map).cast()) : null,
        raw: j,
      );
}

class TarotSummary {
  const TarotSummary(this.score, this.grade, this.text);
  final int score;
  final String grade, text;

  factory TarotSummary.fromJson(Map<String, dynamic> j) =>
      TarotSummary((j['score'] as num).toInt(), j['grade'] as String? ?? '', j['text'] as String? ?? '');
}

/// 예/아니오 한 장의 답: yes | maybe | not_yet
class TarotAnswer {
  const TarotAnswer(this.answer, this.label, this.text);
  final String answer, label, text;

  factory TarotAnswer.fromJson(Map<String, dynamic> j) =>
      TarotAnswer(j['answer'] as String, j['label'] as String, j['text'] as String? ?? '');
}

/// 뽑기 종류. price 가 0보다 크면 포인트로 여는 깊은 풀이(오늘 이미 열었으면 unlocked)
class TarotSpread {
  const TarotSpread(this.code, this.label, this.short, this.desc, this.count, this.positions,
      {this.price = 0, this.unlocked = true});
  final String code, label, short, desc;
  final int count, price;
  final List<String> positions;
  final bool unlocked;

  bool get paid => price > 0 && !unlocked;

  factory TarotSpread.fromJson(Map<String, dynamic> j) => TarotSpread(
        j['code'] as String,
        j['label'] as String,
        j['short'] as String? ?? j['label'] as String,
        j['desc'] as String? ?? '',
        (j['count'] as num).toInt(),
        _sl(j['positions']),
        price: (j['price'] as num?)?.toInt() ?? 0,
        unlocked: j['unlocked'] as bool? ?? true,
      );

  /// 서버가 목록을 못 줄 때(예전 서버) 쓰는 기본 목록
  static const defaults = [
    TarotSpread('three', '세 장 · 과거 현재 미래', '세 장', '지나온 흐름, 지금 모습, 다가올 일을 한 장씩 차근차근 짚어 봐요.', 3,
        ['과거', '현재', '미래']),
    TarotSpread('yesno', '예 / 아니오 한 장', '예/아니오', '궁금한 것 하나를 떠올리고 한 장으로 가볍게 답을 들어 봐요.', 1, ['답']),
    TarotSpread('choice', '두 갈래 선택 · 다섯 장', '두 갈래 선택',
        'A와 B 사이에서 고민될 때, 각각을 골랐을 때의 과정과 결과, 그리고 조언을 봐요.', 5,
        ['A · 과정', 'A · 결과', 'B · 과정', 'B · 결과', '조언']),
    TarotSpread('celtic', '켈틱 크로스 · 열 장', '켈틱 크로스',
        '열 장으로 지금 상황, 가로막는 것, 속마음, 주변, 바람과 결과까지 깊게 풀어 봐요.', 10, []),
  ];
}

class TarotSpreads {
  const TarotSpreads(this.spreads, this.topics);
  final List<TarotSpread> spreads;
  final List<(String, String)> topics;

  static const fallback = TarotSpreads(TarotSpread.defaults, tarotTopics);

  factory TarotSpreads.fromJson(Map<String, dynamic> j) => TarotSpreads(
        _l(j['spreads']).map(TarotSpread.fromJson).toList(),
        [for (final t in _l(j['topics'])) (t['code'] as String, t['label'] as String)],
      );
}

/// 2027 주제별 타로 한 가지
class TarotTheme {
  const TarotTheme(this.code, this.title, this.tags, this.spread, this.topic, this.count, this.spreadLabel);
  final String code, title, spread, topic, spreadLabel;
  final List<String> tags;
  final int count;

  factory TarotTheme.fromJson(Map<String, dynamic> j) => TarotTheme(
        j['code'] as String,
        j['title'] as String,
        _sl(j['tags']),
        j['spread'] as String,
        j['topic'] as String,
        (j['count'] as num).toInt(),
        j['spread_label'] as String,
      );

  TarotSpread get asSpread => TarotSpread(spread, title, '2027 타로', spreadLabel, count, const []);
}

const tarotTopics = [('general', '종합'), ('love', '연애'), ('money', '재물'), ('work', '직장·학업')];

/// 카드 사전 한 장
class TarotDictEntry {
  const TarotDictEntry(this.card, this.keywordsUp, this.keywordsRev, this.symbol, this.textUp, this.textRev);
  final TarotCard card;
  final List<String> keywordsUp, keywordsRev;
  final String symbol;
  final String? textUp, textRev;

  factory TarotDictEntry.fromJson(Map<String, dynamic> j) => TarotDictEntry(
        TarotCard.fromJson(j),
        _sl(j['keywords_up']),
        _sl(j['keywords_rev']),
        j['symbol'] as String? ?? '',
        j['text_up'] as String?,
        j['text_rev'] as String?,
      );
}

/// 꿈해몽 검색 결과
class DreamEntry {
  const DreamEntry(this.keyword, this.category, this.text, {this.match = 'direct', this.matched = ''});
  final String keyword, category, text;

  /// 검색일 때: direct(문장 속 낱말로 찾음) | related(함께 보면 좋은 꿈) | text(풀이에 그 말이 나옴)
  final String match;

  /// direct 는 문장 속 글자(앞산), related 는 함께 보는 꿈(불), text 는 풀이에서 찾은 말
  final String matched;
}

class DreamResult {
  const DreamResult(this.items, this.categories, this.disclaimer, {this.words = const []});
  final List<DreamEntry> items;
  final List<String> categories;
  final String disclaimer;

  /// 검색 문장에서 알아본 꿈(예: 산, 불)
  final List<String> words;

  factory DreamResult.fromJson(Map<String, dynamic> j) => DreamResult(
        _l(j['items'])
            .map((i) => DreamEntry(i['keyword'] as String, i['category'] as String, i['text'] as String,
                match: i['match'] as String? ?? 'direct', matched: i['matched'] as String? ?? ''))
            .toList(),
        [for (final c in (j['categories'] as List? ?? [])) c as String],
        j['disclaimer'] as String? ?? '',
        words: [for (final w in (j['words'] as List? ?? [])) w as String],
      );
}

/// 오늘의 운세 알림 설정(오전·오후). 서버가 한국 시각 pushHour 시(오전), afternoonHour 시(오후)에 보낸다.
class NotificationSettings {
  const NotificationSettings(
      {required this.morningPush, required this.pushHour, this.afternoonPush = false, this.afternoonHour = 15});
  final bool morningPush;
  final int pushHour;
  final bool afternoonPush;
  final int afternoonHour;

  bool get anyOn => morningPush || afternoonPush;

  factory NotificationSettings.fromJson(Map<String, dynamic> j) => NotificationSettings(
        morningPush: j['morning_push'] as bool,
        pushHour: j['push_hour'] as int,
        afternoonPush: j['afternoon_push'] as bool? ?? false,
        afternoonHour: j['afternoon_hour'] as int? ?? 15,
      );

  Map<String, dynamic> toJson() => {
        'morning_push': morningPush,
        'push_hour': pushHour,
        'afternoon_push': afternoonPush,
        'afternoon_hour': afternoonHour,
      };

  NotificationSettings copyWith({bool? morningPush, int? pushHour, bool? afternoonPush, int? afternoonHour}) =>
      NotificationSettings(
        morningPush: morningPush ?? this.morningPush,
        pushHour: pushHour ?? this.pushHour,
        afternoonPush: afternoonPush ?? this.afternoonPush,
        afternoonHour: afternoonHour ?? this.afternoonHour,
      );
}

/// 평생운세: 타고난 성향·분야별 평생 경향, 많거나 없는 오행, 10년 단위 대운 흐름
class Lifetime {
  const Lifetime(this.dayMaster, this.sections, this.elements, this.daeun, this.peakAge, this.age, this.notice,
      this.disclaimer);
  final String dayMaster, notice, disclaimer;
  final List<LifetimeSection> sections;
  final List<LifetimeElement> elements;
  final List<LifetimeDaeun> daeun;
  final int? peakAge;
  final int age;

  factory Lifetime.fromJson(Map<String, dynamic> j) => Lifetime(
        j['day_master'] as String,
        _l(j['sections']).map((s) => LifetimeSection(s['field'] as String, s['label'] as String, s['text'] as String?)).toList(),
        _l(j['elements'])
            .map((e) => LifetimeElement(e['kind'] as String, e['element_ko'] as String, e['text'] as String?))
            .toList(),
        _l(j['daeun'])
            .map((d) => LifetimeDaeun((d['age'] as num).toInt(), d['ganzhi'] as String, d['ten_god'] as String,
                (d['total'] as num).toInt(), d['grade'] as String, d['current'] as bool, d['text'] as String?))
            .toList(),
        j['peak'] == null ? null : (_m(j['peak'])['age'] as num).toInt(),
        (j['age'] as num).toInt(),
        j['notice'] as String,
        j['disclaimer'] as String,
      );
}

class LifetimeSection {
  const LifetimeSection(this.field, this.label, this.text);
  final String field, label;
  final String? text;
}

class LifetimeElement {
  const LifetimeElement(this.kind, this.elementKo, this.text);
  final String kind, elementKo; // kind: many | few
  final String? text;
}

class LifetimeDaeun {
  const LifetimeDaeun(this.age, this.ganzhi, this.tenGod, this.total, this.grade, this.current, this.text);
  final int age, total;
  final String ganzhi, tenGod, grade;
  final bool current;
  final String? text;
}

/// 출석하기: 그달 도장 찍은 날, 연속 출석
class Attendance {
  const Attendance(this.month, this.days, this.today, this.checkedToday, this.streak, this.bestStreak, this.total,
      this.message,
      {this.points = 0, this.ounwan});
  final String month;
  final Set<DateTime> days; // 날짜만(시각 없음)
  final DateTime today;
  final bool checkedToday;
  final int streak, bestStreak, total;
  final String? message;
  final int points; // 방금 도장으로 받은 포인트
  final Ounwan? ounwan; // 오운완 이벤트(없거나 active=false 면 예전 출석)

  bool get ounwanOn => ounwan?.active ?? false;

  factory Attendance.fromJson(Map<String, dynamic> j) => Attendance(
        j['month'] as String,
        {for (final d in j['days'] as List) DateTime.parse(d as String)},
        DateTime.parse(j['today'] as String),
        j['checked_today'] as bool,
        (j['streak'] as num).toInt(),
        (j['best_streak'] as num).toInt(),
        (j['total'] as num).toInt(),
        j['message'] as String?,
        points: (j['points'] as num?)?.toInt() ?? 0,
        ounwan: j['ounwan'] == null ? null : Ounwan.fromJson((j['ounwan'] as Map).cast()),
      );
}

/// 오운완(오늘의 운세 완료) 출석 이벤트: 오늘의 운세를 보면 도장, 연속 보상표, 이달 목표
class Ounwan {
  const Ounwan({
    required this.active,
    required this.title,
    this.end,
    required this.milestones,
    required this.repeat,
    this.next,
    required this.monthDays,
    required this.monthGoalDays,
    required this.monthGoalPoints,
    required this.monthGoalDone,
    this.todayVia,
    this.rewards = const [],
  });
  final bool active;
  final String title;
  final DateTime? end;
  final List<({int days, int points})> milestones;
  final bool repeat;
  final ({int days, int points, int left})? next; // days = 그때의 연속 일수
  final int monthDays, monthGoalDays, monthGoalPoints;
  final bool monthGoalDone;
  final String? todayVia; // fortune | button | null
  final List<({String label, int points})> rewards;

  int get cycle => milestones.isEmpty ? 0 : milestones.map((m) => m.days).reduce((a, b) => a > b ? a : b);

  factory Ounwan.fromJson(Map<String, dynamic> j) {
    final n = j['next'] as Map?;
    int i(Object? v) => (v as num).toInt();
    return Ounwan(
      active: j['active'] as bool,
      title: j['title'] as String,
      end: j['end'] == null ? null : DateTime.parse(j['end'] as String),
      milestones: [for (final m in j['milestones'] as List) (days: i(m['days']), points: i(m['points']))],
      repeat: j['repeat'] as bool? ?? false,
      next: n == null ? null : (days: i(n['days']), points: i(n['points']), left: i(n['left'])),
      monthDays: i(j['month_days']),
      monthGoalDays: i(j['month_goal_days']),
      monthGoalPoints: i(j['month_goal_points']),
      monthGoalDone: j['month_goal_done'] as bool? ?? false,
      todayVia: j['today_via'] as String?,
      rewards: [for (final r in (j['rewards'] as List?) ?? const []) (label: r['label'] as String, points: i(r['points']))],
    );
  }
}
