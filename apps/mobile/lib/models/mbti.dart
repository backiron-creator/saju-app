// MBTI × 사주 × 타로 함께 보기(GET /profiles/{id}/mbti). 서버가 계산·문장을 다 주고 앱은 보여 주기만 한다.
// 문장(text)은 운영자가 검수·게시하기 전이면 null.

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();

const mbtiTypes = [
  'ISTJ', 'ISFJ', 'INFJ', 'INTJ', 'ISTP', 'ISFP', 'INFP', 'INTP', //
  'ESTP', 'ESFP', 'ENFP', 'ENTP', 'ESTJ', 'ESFJ', 'ENFJ', 'ENTJ',
];

class MbtiAxis {
  const MbtiAxis(this.axis, this.label, this.sajuLetter, this.sajuLetterKo, this.sajuPct, this.myLetter,
      this.myLetterKo, this.same, this.text);
  final String axis, label, sajuLetter, sajuLetterKo, myLetter, myLetterKo;
  final int sajuPct;
  final bool same;
  final String? text;

  factory MbtiAxis.fromJson(Map<String, dynamic> j) => MbtiAxis(
        j['axis'] as String,
        j['label'] as String,
        j['saju_letter'] as String,
        j['saju_letter_ko'] as String,
        (j['saju_pct'] as num).toInt(),
        j['my_letter'] as String,
        j['my_letter_ko'] as String,
        j['same'] as bool,
        j['text'] as String?,
      );
}

class MbtiTarot {
  const MbtiTarot(this.name, this.reversed, this.elementKo, this.relation, this.text, this.advice);
  final String name, elementKo, relation; // relation: good|mid|care
  final bool reversed;
  final String? text, advice;

  factory MbtiTarot.fromJson(Map<String, dynamic> j) => MbtiTarot(j['name'] as String, j['reversed'] as bool,
      j['element_ko'] as String, j['relation'] as String, j['text'] as String?, j['advice'] as String?);
}

class MbtiReading {
  const MbtiReading({
    required this.mbti,
    required this.type,
    required this.nickname,
    required this.typeText,
    required this.sajuType,
    required this.sajuNickname,
    required this.matches,
    required this.axes,
    required this.temperament,
    required this.dayStem,
    required this.dayElementKo,
    required this.dayText,
    required this.yongElementKo,
    required this.tarot,
    required this.score,
    required this.summary,
    required this.notice,
    required this.disclaimer,
  });
  final String? mbti, typeText, dayText, summary;
  final String type, nickname, sajuType, sajuNickname, temperament, dayStem, dayElementKo, yongElementKo;
  final String notice, disclaimer;
  final int? matches;
  final int score;
  final List<MbtiAxis> axes;
  final MbtiTarot tarot;

  factory MbtiReading.fromJson(Map<String, dynamic> j) {
    final dm = _m(j['day_master']);
    return MbtiReading(
      mbti: j['mbti'] as String?,
      type: j['type'] as String,
      nickname: j['nickname'] as String,
      typeText: j['type_text'] as String?,
      sajuType: j['saju_type'] as String,
      sajuNickname: j['saju_nickname'] as String,
      matches: (j['matches'] as num?)?.toInt(),
      axes: (j['axes'] as List).map((a) => MbtiAxis.fromJson(_m(a))).toList(),
      temperament: j['temperament'] as String,
      dayStem: dm['stem'] as String,
      dayElementKo: dm['element_ko'] as String,
      dayText: dm['text'] as String?,
      yongElementKo: j['yong_element_ko'] as String,
      tarot: MbtiTarot.fromJson(_m(j['tarot'])),
      score: (j['score'] as num).toInt(),
      summary: j['summary'] as String?,
      notice: j['notice'] as String,
      disclaimer: j['disclaimer'] as String,
    );
  }
}
