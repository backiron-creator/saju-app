// 바이오리듬·고민 구슬·취업운(서버 services/life.py)

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) => v == null ? const [] : (v as List).map(_m).toList();
int _i(Object? v) => (v as num).toInt();

class BioToday {
  const BioToday(this.kind, this.label, this.value, this.state, this.turning, this.text);
  final String kind, label, state, text;
  final int value;
  final bool turning;
}

class BioPoint {
  const BioPoint(this.date, this.offset, this.values);
  final DateTime date;
  final int offset;
  final Map<String, int> values;
}

class Biorhythm {
  const Biorhythm(this.date, this.daysLived, this.today, this.headline, this.series, this.notice);
  final String date, headline, notice;
  final int daysLived;
  final List<BioToday> today;
  final List<BioPoint> series;

  factory Biorhythm.fromJson(Map<String, dynamic> j) => Biorhythm(
        j['date'] as String,
        _i(j['days_lived']),
        _l(j['today'])
            .map((t) => BioToday(t['kind'] as String, t['label'] as String, _i(t['value']), t['state'] as String,
                t['turning'] as bool, t['text'] as String))
            .toList(),
        j['headline'] as String,
        _l(j['series'])
            .map((s) => BioPoint(DateTime.parse(s['date'] as String), _i(s['offset']),
                {for (final k in const ['physical', 'emotional', 'intellectual']) k: _i(s[k])}))
            .toList(),
        j['notice'] as String,
      );
}

class Ability {
  const Ability(this.group, this.name, this.desc, this.score);
  final String group, name, desc;
  final int score;
}

class CareerReading {
  const CareerReading(this.abilities, this.best, this.jobTitle, this.jobs, this.jobText, this.year, this.yearTenGod,
      this.yearScore, this.yearGrade, this.yearText, this.notice);
  final List<Ability> abilities;
  final Ability best;
  final String jobTitle, jobText, yearTenGod, yearGrade, yearText, notice;
  final List<String> jobs;
  final int year, yearScore;

  factory CareerReading.fromJson(Map<String, dynamic> j) {
    Ability ab(Map<String, dynamic> a) =>
        Ability(a['group'] as String, a['name'] as String, a['desc'] as String, _i(a['score']));
    final jb = _m(j['jobs']), y = _m(j['year']);
    return CareerReading(
      _l(j['abilities']).map(ab).toList(),
      ab(_m(j['best'])),
      jb['title'] as String,
      (jb['examples'] as List).cast<String>(),
      jb['text'] as String,
      _i(y['year']),
      y['ten_god'] as String,
      _i(y['score']),
      y['grade'] as String,
      y['text'] as String,
      j['notice'] as String,
    );
  }
}
