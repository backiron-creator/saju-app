// 심리풀이(GET /psych, /psych/{id}, POST /psych/{id}/result). 재미용 테스트, 로그인 없이.

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) => v == null ? const [] : (v as List).map(_m).toList();

class PsychTestInfo {
  const PsychTestInfo(this.id, this.title, this.subtitle, this.icon, this.count);
  final String id, title, subtitle, icon;
  final int count;
  factory PsychTestInfo.fromJson(Map<String, dynamic> j) => PsychTestInfo(j['id'] as String, j['title'] as String,
      j['subtitle'] as String, j['icon'] as String? ?? '', (j['count'] as num? ?? 6).toInt());
}

class PsychQuestion {
  const PsychQuestion(this.text, this.options);
  final String text;
  final List<String> options;
}

class PsychTest {
  const PsychTest(this.info, this.questions);
  final PsychTestInfo info;
  final List<PsychQuestion> questions;
  factory PsychTest.fromJson(Map<String, dynamic> j) => PsychTest(
      PsychTestInfo.fromJson(j),
      _l(j['questions'])
          .map((q) => PsychQuestion(q['text'] as String, [for (final o in q['options'] as List) '$o']))
          .toList());
}

class PsychShare {
  const PsychShare(this.name, this.percent);
  final String name;
  final int percent;
}

class PsychResult {
  const PsychResult(this.title, this.name, this.summary, this.body, this.tip, this.share, this.notice);
  final String title, name, summary, body, tip, notice;
  final List<PsychShare> share;
  factory PsychResult.fromJson(Map<String, dynamic> j) => PsychResult(
      j['title'] as String,
      j['name'] as String,
      j['summary'] as String,
      j['body'] as String,
      j['tip'] as String,
      _l(j['share']).map((s) => PsychShare(s['name'] as String, (s['percent'] as num).toInt())).toList(),
      j['notice'] as String? ?? '');
}
