// 만세력 깊게 보기(사주 풀이 응답의 chart). 원국 표 줄·관계 선·오행 비율·신강약 구간·오행 처방.

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) =>
    v == null ? const [] : (v as List).map(_m).toList();

class ChartColumn {
  const ChartColumn(this.j);
  final Map<String, dynamic> j;
  String get pillar => j['pillar'] as String;
  String get label => j['label'] as String;
  bool get empty => j['empty'] as bool;
  String get stem => j['stem'] as String? ?? '';
  String get branch => j['branch'] as String? ?? '';
  String get stemTenGod => j['stem_ten_god'] as String? ?? '';
  String get branchTenGod => j['branch_ten_god'] as String? ?? '';
  List<Map<String, dynamic>> get hidden => _l(j['hidden']);
  String get stage12 => j['stage12'] as String? ?? '';
  String get stage12Desc => j['stage12_desc'] as String? ?? '';
  String get sal12 => j['sal12'] as String? ?? '';
  List<String> get shinsal =>
      ((j['shinsal'] as List?) ?? const []).cast<String>();
}

class ChartLink {
  const ChartLink(
    this.kind,
    this.part,
    this.pillars,
    this.pillarsKo,
    this.name,
    this.tone,
    this.desc,
  );
  final String kind, part, name, tone, desc;
  final List<String> pillars, pillarsKo;
  bool get good => tone == 'good';
}

class ChartElement {
  const ChartElement(
    this.ko,
    this.hanja,
    this.count,
    this.percent,
    this.state,
    this.stateDesc,
    this.group,
    this.isMe,
  );
  final String ko, hanja, state, stateDesc, group;
  final int count, percent;
  final bool isMe;
}

class ChartTenGod {
  const ChartTenGod(this.name, this.group, this.count, this.percent);
  final String name, group;
  final int count, percent;
}

class ChartBand {
  const ChartBand(this.label, this.from, this.to);
  final String label;
  final double from, to;
}

class ChartRx {
  const ChartRx(this.j);
  final Map<String, dynamic> j;
  String get element => j['element_ko'] as String;
  String get hanja => j['element_hanja'] as String;
  String get why => j['why'] as String;
  String operator [](String k) => '${j[k] ?? ''}';
}

class SajuChart {
  const SajuChart({
    required this.columns,
    required this.links,
    required this.elements,
    required this.generate,
    required this.control,
    required this.tenGods,
    required this.strengthLabel,
    required this.strengthPercent,
    required this.strengthDesc,
    required this.bands,
    required this.prescription,
  });
  final List<ChartColumn> columns; // 시·일·월·연 순서
  final List<ChartLink> links;
  final List<ChartElement> elements;
  final String generate, control;
  final List<ChartTenGod> tenGods;
  final String strengthLabel, strengthDesc;
  final int strengthPercent;
  final List<ChartBand> bands;
  final List<ChartRx> prescription;

  factory SajuChart.fromJson(Map<String, dynamic> j) {
    final el = _m(j['elements']);
    final st = _m(j['strength']);
    return SajuChart(
      columns: _l(j['table']).map(ChartColumn.new).toList(),
      links: _l(j['links'])
          .map(
            (e) => ChartLink(
              e['kind'] as String,
              e['part'] as String,
              (e['pillars'] as List).cast<String>(),
              (e['pillars_ko'] as List).cast<String>(),
              e['name'] as String,
              e['tone'] as String,
              e['desc'] as String,
            ),
          )
          .toList(),
      elements: _l(el['items'])
          .map(
            (e) => ChartElement(
              e['element_ko'] as String,
              e['element_hanja'] as String,
              (e['count'] as num).toInt(),
              (e['percent'] as num).toInt(),
              e['state'] as String,
              e['state_desc'] as String,
              e['group'] as String,
              e['is_me'] as bool,
            ),
          )
          .toList(),
      generate: el['generate'] as String,
      control: el['control'] as String,
      tenGods: _l(el['ten_gods'])
          .map(
            (e) => ChartTenGod(
              e['name'] as String,
              e['group'] as String,
              (e['count'] as num).toInt(),
              (e['percent'] as num).toInt(),
            ),
          )
          .toList(),
      strengthLabel: st['label'] as String,
      strengthPercent: (st['percent'] as num).toInt(),
      strengthDesc: st['desc'] as String,
      bands: _l(st['bands'])
          .map(
            (b) => ChartBand(
              b['label'] as String,
              (b['from'] as num).toDouble(),
              (b['to'] as num).toDouble(),
            ),
          )
          .toList(),
      prescription: _l(j['prescription']).map(ChartRx.new).toList(),
    );
  }
}

/// 일진 달력(GET /profiles/{id}/calendar)
class CalendarDay {
  const CalendarDay(
    this.date,
    this.weekday,
    this.ganzhi,
    this.tenGod,
    this.score,
    this.grade,
    this.lunar,
  );
  final DateTime date;
  final int weekday; // 0=월
  final String ganzhi, tenGod, grade, lunar;
  final int score;
}

class SajuCalendar {
  const SajuCalendar(this.year, this.month, this.today, this.days, this.notice);
  final int year, month;
  final String today, notice;
  final List<CalendarDay> days;

  factory SajuCalendar.fromJson(Map<String, dynamic> j) => SajuCalendar(
    (j['year'] as num).toInt(),
    (j['month'] as num).toInt(),
    j['today'] as String,
    _l(j['days'])
        .map(
          (d) => CalendarDay(
            DateTime.parse(d['date'] as String),
            (d['weekday'] as num).toInt(),
            d['ganzhi'] as String,
            d['ten_god'] as String,
            (d['score'] as num).toInt(),
            d['grade'] as String,
            d['lunar'] as String,
          ),
        )
        .toList(),
    j['notice'] as String,
  );
}

/// 이레치 행운(GET /profiles/{id}/lucky-week)
class LuckyDay {
  const LuckyDay(this.j);
  final Map<String, dynamic> j;
  DateTime get date => DateTime.parse(j['date'] as String);
  String get weekday => j['weekday'] as String;
  String get ganzhi => j['ganzhi'] as String;
  String get elementKo => j['element_ko'] as String;
  String operator [](String k) => '${j[k] ?? ''}';
}

class LuckyWeek {
  const LuckyWeek(this.days, this.notice);
  final List<LuckyDay> days;
  final String notice;
  factory LuckyWeek.fromJson(Map<String, dynamic> j) =>
      LuckyWeek(_l(j['days']).map(LuckyDay.new).toList(), j['notice'] as String);
}
