// 신년운세 깊게 보기(GET /profiles/{id}/newyear). 서버가 계산·문장을 다 주고 앱은 보여 주기만 한다.
// 문장(text)은 운영자가 검수·게시하기 전이면 null.

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) => v == null ? const [] : (v as List).map(_m).toList();

/// 이름과 풀이 한 쌍(12신살·12운성·귀인)
class NyNote {
  const NyNote(this.name, this.text);
  final String name;
  final String? text;
  factory NyNote.fromJson(Map<String, dynamic> j) => NyNote(j['name'] as String, j['text'] as String?);
}

/// 올해 기운과 내 사주 사이의 합·충 하나
class NyRelation {
  const NyRelation(this.relation, this.withKo, this.chars, this.text);
  final String relation;
  final List<String> withKo, chars;
  final String? text;
  factory NyRelation.fromJson(Map<String, dynamic> j) => NyRelation(
    j['relation'] as String,
    [for (final w in (j['with_ko'] as List? ?? const [])) '$w'],
    [for (final c in (j['chars'] as List? ?? const [])) '$c'],
    j['text'] as String?,
  );
}

/// 점수 한 칸(한 해 분야별 총평, 달별 재물·직장·애정·건강)
class NyScore {
  const NyScore(this.label, this.score, this.grade, this.text, {this.headText, this.relText, this.tipText});
  final String label, grade;
  final int score;
  final String? text, headText, relText, tipText;
  factory NyScore.fromJson(Map<String, dynamic> j) => NyScore(
    j['label'] as String,
    (j['score'] as num).toInt(),
    j['grade'] as String,
    j['text'] as String?,
    headText: j['head_text'] as String?,
    relText: j['rel_text'] as String?,
    tipText: j['tip_text'] as String?,
  );
}

class NyMonth {
  const NyMonth({
    required this.month,
    required this.ganzhi,
    required this.tenGod,
    required this.total,
    required this.grade,
    required this.relations,
    required this.text,
    this.relText,
    required this.sal12,
    required this.guin,
    required this.fields,
  });
  final int month, total;
  final String ganzhi, tenGod, grade;
  final List<String> relations;
  final String? text, relText;
  final NyNote sal12;
  final List<NyNote> guin;
  final List<NyScore> fields;

  factory NyMonth.fromJson(Map<String, dynamic> j) => NyMonth(
    month: (j['month'] as num).toInt(),
    ganzhi: j['ganzhi'] as String,
    tenGod: j['ten_god'] as String,
    total: (j['total'] as num).toInt(),
    grade: j['grade'] as String,
    relations: [for (final r in (j['relations'] as List? ?? const [])) '$r'],
    text: j['text'] as String?,
    relText: j['rel_text'] as String?,
    sal12: NyNote(j['sal12'] as String, j['sal12_text'] as String?),
    guin: _l(j['guin']).map(NyNote.fromJson).toList(),
    fields: _l(j['fields']).map(NyScore.fromJson).toList(),
  );
}

/// 요약 한 칸: 가장 좋은 것·주의할 것(분야와 달)
class NyPick {
  const NyPick(this.label, this.score, this.month, this.monthTotal, this.text);
  final String label;
  final int score, month, monthTotal;
  final String? text;
  factory NyPick.fromJson(Map<String, dynamic> j) => NyPick(j['label'] as String, (j['score'] as num).toInt(),
      (j['month'] as num).toInt(), (j['month_total'] as num).toInt(), j['text'] as String?);
}

class NewYearDeep {
  const NewYearDeep({
    this.best,
    this.caution,
    this.advice,
    required this.year,
    required this.ganzhi,
    required this.tenGod,
    required this.total,
    required this.relations,
    required this.relationsNoneText,
    required this.sal12,
    required this.stage12,
    required this.guin,
    required this.study,
    this.fields = const [],
    required this.months,
    required this.notice,
    required this.disclaimer,
  });
  final int year, total;
  final String ganzhi, tenGod, notice, disclaimer;
  final List<NyRelation> relations;
  final String? relationsNoneText;
  final NyNote sal12, stage12;
  final List<NyNote> guin;
  final NyScore study;
  final List<NyScore> fields; // 분야별 총평(총운·재물·직장·애정·건강·학업·계약)
  final List<NyMonth> months;
  // 요약(2026-12-18): 가장 좋은 것·주의할 것·올해의 조언
  final NyPick? best, caution;
  final String? advice;

  factory NewYearDeep.fromJson(Map<String, dynamic> j) => NewYearDeep(
    best: j['summary'] == null ? null : NyPick.fromJson(_m(_m(j['summary'])['best'])),
    caution: j['summary'] == null ? null : NyPick.fromJson(_m(_m(j['summary'])['caution'])),
    advice: j['summary'] == null ? null : _m(_m(j['summary'])['advice'])['text'] as String?,
    year: (j['year'] as num).toInt(),
    ganzhi: j['ganzhi'] as String,
    tenGod: j['ten_god'] as String,
    total: (j['total'] as num).toInt(),
    relations: _l(j['relations']).map(NyRelation.fromJson).toList(),
    relationsNoneText: j['relations_none_text'] as String?,
    sal12: NyNote.fromJson(_m(j['sal12'])),
    stage12: NyNote.fromJson(_m(j['stage12'])),
    guin: _l(j['guin']).map(NyNote.fromJson).toList(),
    study: NyScore.fromJson(_m(j['study'])),
    fields: _l(j['fields']).map(NyScore.fromJson).toList(),
    months: _l(j['months']).map(NyMonth.fromJson).toList(),
    notice: j['notice'] as String? ?? '',
    disclaimer: j['disclaimer'] as String? ?? '',
  );
}
