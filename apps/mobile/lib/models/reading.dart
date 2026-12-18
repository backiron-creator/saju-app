// 사주 자세한 풀이(GET /profiles/{id}/saju/reading). 서버가 계산·문장을 다 주고 앱은 보여 주기만 한다.
// 문장(text)은 운영자가 검수·게시하기 전이면 null.

import 'chart.dart';

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) => v == null ? const [] : (v as List).map(_m).toList();
String? _s(Object? v) => v as String?;

class ReadingNote {
  const ReadingNote(this.title, this.sub, this.text);
  final String title;
  final String? sub, text;
}

class ReadingGod {
  const ReadingGod(this.role, this.label, this.elementKo, this.elementHanja);
  final String role, label, elementKo, elementHanja;
}

class ReadingChip {
  const ReadingChip(this.tag, this.tone, this.text);
  final String tag, tone; // tone: good | warn | info
  final String? text;
}

/// 여덟 글자 중 한 자리(일간 제외)
class ReadingPosition {
  const ReadingPosition(this.label, this.meaning, this.char, this.tenGod, this.text);
  final String label, meaning;
  final String? char, tenGod, text; // 시간 모름이면 char 가 null
}

class ReadingStage {
  const ReadingStage(this.label, this.span, this.pillar, this.ganzhi, this.text, this.extra);
  final String label, span, pillar;
  final String? ganzhi, text, extra;
}

/// 대운(10년) 또는 세운(한 해) 한 칸
class ReadingFlow {
  const ReadingFlow({
    required this.title,
    required this.ganzhi,
    required this.stemTenGod,
    required this.branchTenGod,
    required this.baseDesc,
    required this.luck,
    required this.chips,
    required this.current,
    required this.text,
    this.easyText,
    this.months = const [],
    this.age,
    this.year,
    this.month,
    this.nextYear = false,
  });
  final String title, ganzhi, stemTenGod, branchTenGod;
  final String? baseDesc, luck, text; // luck: good(용신운) | bad(기신운) | null
  final String? easyText; // 나이대에 맞춘 쉬운 설명(대운·세운)
  final List<ReadingFlow> months; // 세운만: 절기 달 12개(양력 2월 무렵부터)
  final int? month; // 달만: 양력 달(대략)
  final bool nextYear; // 달만: 다음 해 1월
  final List<ReadingChip> chips;
  final bool current;
  final int? age, year;

  static ReadingFlow fromJson(Map<String, dynamic> j, {required bool isYear, int? thisYear}) => ReadingFlow(
    title: j['month'] != null
        ? '${j['month']}월'
        : isYear
        ? '${j['year']}년'
        : '${j['age']}세',
    ganzhi: j['ganzhi'] as String,
    stemTenGod: j['stem_ten_god'] as String,
    branchTenGod: j['branch_ten_god'] as String,
    baseDesc: _s(j['base_desc']),
    luck: _s(j['luck']),
    chips: _l(j['chips']).map((c) => ReadingChip(c['tag'] as String, c['tone'] as String, _s(c['text']))).toList(),
    current: isYear ? j['year'] == thisYear : j['current'] as bool? ?? false,
    text: _s(j['text']),
    easyText: _s(j['easy_text']),
    months: _l(j['months']).map((m) => ReadingFlow.fromJson(m, isYear: false)).toList(),
    month: (j['month'] as num?)?.toInt(),
    nextYear: j['next_year'] as bool? ?? false,
    age: (j['age'] as num?)?.toInt(),
    year: (j['year'] as num?)?.toInt(),
  );
}

class SajuReading {
  const SajuReading({
    required this.hourUnknown,
    required this.dayMaster,
    required this.dayMasterElement,
    required this.yinYang,
    required this.dayPillar,
    required this.dayMasterText,
    required this.dayBranchText,
    this.chart,
    required this.strongElements,
    required this.lackElements,
    required this.balancedText,
    required this.strengthLabel,
    required this.strengthPercent,
    required this.strengthText,
    required this.yongElement,
    required this.yongHanja,
    required this.yongGroup,
    required this.yongWhy,
    required this.yongText,
    required this.gods,
    required this.johuText,
    required this.johuAgrees,
    required this.johuElement,
    required this.gaeun,
    required this.gyeokName,
    required this.gyeokBasis,
    required this.gyeokText,
    required this.groupCounts,
    required this.strongGroups,
    required this.lackGroups,
    required this.shinsal,
    required this.gongmang,
    required this.stages,
    this.positions = const [],
    this.fun,
    required this.daeunDirection,
    required this.daeunStartAge,
    required this.daeun,
    required this.years,
    required this.notice,
    required this.disclaimer,
  });

  final bool hourUnknown;
  final String dayMaster, dayMasterElement, yinYang, dayPillar;
  final String? dayMasterText, dayBranchText;
  final List<ReadingNote> strongElements, lackElements;
  final String? balancedText;
  final String strengthLabel;
  final int strengthPercent;
  final String? strengthText;
  final String yongElement, yongHanja, yongGroup, yongWhy;
  final String? yongText;
  final List<ReadingGod> gods;
  final String? johuText, johuElement;
  final bool johuAgrees;
  final Map<String, String> gaeun; // direction, color, number
  final String gyeokName, gyeokBasis;
  final String? gyeokText;
  final Map<String, int> groupCounts; // 비겁 식상 재성 관성 인성
  final List<ReadingNote> strongGroups, lackGroups;
  final List<ReadingNote> shinsal; // title=이름, sub=자리
  final List<String> gongmang;
  final List<ReadingStage> stages;
  final List<ReadingPosition> positions;
  final ReadingFun? fun;
  final String? daeunDirection;
  final int? daeunStartAge;
  final List<ReadingFlow> daeun, years;
  final String notice, disclaimer;
  final SajuChart? chart;

  factory SajuReading.fromJson(Map<String, dynamic> j) {
    final b = _m(j['basic']);
    final el = _m(j['elements']);
    final st = _m(j['strength']);
    final y = _m(j['yongshin']);
    final johu = y['johu'] == null ? null : _m(y['johu']);
    final g = _m(j['gyeokguk']);
    final tg = _m(j['ten_gods']);
    final du = _m(j['daeun']);
    final years = _l(j['years']);
    final thisYear = years.isEmpty ? null : (years.first['year'] as num).toInt();
    return SajuReading(
      hourUnknown: j['hour_unknown'] as bool,
      dayMaster: b['day_master'] as String,
      dayMasterElement: b['element_ko'] as String,
      yinYang: b['yin_yang'] as String,
      dayPillar: b['day_pillar'] as String,
      dayMasterText: _s(b['text']),
      dayBranchText: _s(b['branch_text']),
      strongElements: _l(el['strong']).map((e) => ReadingNote(e['element_ko'] as String, null, _s(e['text']))).toList(),
      lackElements: _l(el['lack']).map((e) => ReadingNote(e['element_ko'] as String, null, _s(e['text']))).toList(),
      balancedText: _s(el['balanced_text']),
      strengthLabel: st['label'] as String,
      strengthPercent: (st['percent'] as num).toInt(),
      strengthText: _s(st['text']),
      yongElement: y['element_ko'] as String,
      yongHanja: y['element_hanja'] as String,
      yongGroup: y['group'] as String,
      yongWhy: y['why'] as String,
      yongText: _s(y['text']),
      gods: _l(y['gods'])
          .map(
            (e) => ReadingGod(
              e['role'] as String,
              e['label'] as String,
              e['element_ko'] as String,
              e['element_hanja'] as String,
            ),
          )
          .toList(),
      johuText: johu == null ? null : _s(johu['text']),
      johuElement: johu == null ? null : _s(johu['element_ko']),
      johuAgrees: johu?['agrees'] as bool? ?? false,
      gaeun: _m(y['gaeun']).map((k, v) => MapEntry(k, '$v')),
      gyeokName: g['name'] as String,
      gyeokBasis: g['basis'] as String,
      gyeokText: _s(g['text']),
      groupCounts: _m(tg['counts']).map((k, v) => MapEntry(k, (v as num).toInt())),
      strongGroups: _l(tg['strong'])
          .map((e) => ReadingNote(e['label'] as String, _s(e['desc']), _s(e['text'])))
          .toList(),
      lackGroups: _l(tg['lack']).map((e) => ReadingNote(e['label'] as String, _s(e['desc']), _s(e['text']))).toList(),
      shinsal: _l(j['shinsal'])
          .map((e) => ReadingNote(e['name'] as String, (e['where'] as List).join(' · '), _s(e['text'])))
          .toList(),
      gongmang: (j['gongmang'] as List).cast<String>(),
      stages: _l(j['stages'])
          .map(
            (e) => ReadingStage(
              e['label'] as String,
              e['span'] as String,
              e['pillar'] as String,
              _s(e['ganzhi']),
              _s(e['text']),
              _s(e['extra_text']),
            ),
          )
          .toList(),
      positions: _l(j['positions'])
          .map(
            (e) => ReadingPosition(
              e['label'] as String,
              e['meaning'] as String,
              _s(e['char']),
              _s(e['ten_god']),
              _s(e['text']),
            ),
          )
          .toList(),
      fun: j['fun'] == null ? null : ReadingFun.fromJson(_m(j['fun'])),
      daeunDirection: _s(du['direction']),
      daeunStartAge: (du['start_age'] as num?)?.toInt(),
      daeun: _l(du['items']).map((e) => ReadingFlow.fromJson(e, isYear: false)).toList(),
      years: years.map((e) => ReadingFlow.fromJson(e, isYear: true, thisYear: thisYear)).toList(),
      notice: j['notice'] as String,
      disclaimer: j['disclaimer'] as String,
      chart: j['chart'] == null ? null : SajuChart.fromJson(_m(j['chart'])),
    );
  }
}

/// 재미로 보는 사주: 일주 캐릭터, 잘 맞는 띠·조심할 띠, 기운을 채우는 음식
class ReadingFun {
  const ReadingFun({
    required this.name,
    required this.dayPillar,
    required this.characterText,
    required this.goodAnimals,
    required this.badAnimals,
    required this.goodPerson,
    required this.badPerson,
    required this.yongFood,
    required this.heeFood,
    required this.giFood,
    required this.foodNote,
  });
  final String name, dayPillar, characterText, goodPerson, badPerson, foodNote;
  final List<String> goodAnimals, badAnimals;
  final Map<String, dynamic> yongFood, heeFood, giFood; // element_ko, taste, tone, foods[], menu[], plain

  factory ReadingFun.fromJson(Map<String, dynamic> j) {
    final c = _m(j['character']), m = _m(j['match']), f = _m(j['food']);
    return ReadingFun(
      name: c['name'] as String,
      dayPillar: c['day_pillar'] as String,
      characterText: c['text'] as String,
      goodAnimals: (m['good'] as List).cast<String>(),
      badAnimals: (m['bad'] as List).cast<String>(),
      goodPerson: m['good_person'] as String,
      badPerson: m['bad_person'] as String,
      yongFood: _m(f['yong']),
      heeFood: _m(f['hee']),
      giFood: _m(f['gi']),
      foodNote: f['note'] as String,
    );
  }
}
