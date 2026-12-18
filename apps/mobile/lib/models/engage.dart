// 앱 활성화 기능: 가족 함께 보기, 운세 일기, 좋은 날 고르기(택일), 이번 주 순위, 소원·부적.
// 서버가 계산·문장을 다 주고 앱은 보여 주기만 한다.

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) => ((v as List?) ?? const []).map(_m).toList();
int _i(Object? v) => (v as num).toInt();

// ---------- 가족 함께 보기 (GET /family/today) ----------

class FamilyMember {
  const FamilyMember({
    required this.profileId,
    required this.nickname,
    required this.relationKo,
    required this.rank,
    required this.total,
    required this.grade,
    required this.line,
    required this.bestLabel,
    required this.bestScore,
    required this.luckyColor,
    required this.luckyItem,
    this.scores = const {},
  });
  final String profileId, nickname, relationKo, grade, bestLabel;
  final int rank, total, bestScore;
  final String? line, luckyColor, luckyItem;
  final Map<String, (String, int, String)> scores; // field → (이름, 점수, 등급)

  int scoreOf(String field) => field == 'total' ? total : (scores[field]?.$2 ?? total);
  String gradeOf(String field) => field == 'total' ? grade : (scores[field]?.$3 ?? grade);

  factory FamilyMember.fromJson(Map<String, dynamic> j) => FamilyMember(
        profileId: j['profile_id'] as String,
        nickname: j['nickname'] as String,
        relationKo: j['relation_ko'] as String,
        rank: _i(j['rank']),
        total: _i(j['total']),
        grade: j['grade'] as String,
        line: j['line'] as String?,
        bestLabel: _m(j['best_field'])['label'] as String,
        bestScore: _i(_m(j['best_field'])['score']),
        luckyColor: j['lucky_color'] as String?,
        luckyItem: j['lucky_item'] as String?,
        scores: j['scores'] == null
            ? const {}
            : _m(j['scores']).map((k, v) => MapEntry(k, (_m(v)['label'] as String, _i(_m(v)['score']), _m(v)['grade'] as String))),
      );
}

class FamilyToday {
  const FamilyToday(this.date, this.members, this.headline, this.cheer, this.canAdd, this.shareText, this.notice);
  final String date, shareText, notice;
  final List<FamilyMember> members;
  final String? headline, cheer;
  final bool canAdd;

  factory FamilyToday.fromJson(Map<String, dynamic> j) => FamilyToday(
        j['date'] as String,
        _l(j['members']).map(FamilyMember.fromJson).toList(),
        j['headline'] as String?,
        j['cheer'] as String?,
        j['can_add'] as bool? ?? true,
        j['share_text'] as String,
        j['notice'] as String? ?? '',
      );
}

// ---------- 운세 일기 (GET /profiles/{id}/diary) ----------

const diaryHits = [('yes', '잘 맞았어요', '🎯'), ('some', '조금 맞았어요', '🙂'), ('no', '안 맞았어요', '🤔')];
const diaryMoods = [('good', '좋았어요', '😊'), ('soso', '그냥 그래요', '😐'), ('bad', '힘들었어요', '😢')];

String diaryEmoji(String hit) => diaryHits.firstWhere((h) => h.$1 == hit, orElse: () => diaryHits.last).$3;

class DiaryEntry {
  const DiaryEntry(this.day, this.hit, this.hitKo, this.mood, this.memo, this.score);
  final String day, hit, hitKo, memo;
  final String? mood;
  final int score;

  factory DiaryEntry.fromJson(Map<String, dynamic> j) => DiaryEntry(j['day'] as String, j['hit'] as String,
      j['hit_ko'] as String, j['mood'] as String?, j['memo'] as String? ?? '', _i(j['score']));
}

class DiaryStats {
  const DiaryStats(this.count, this.yes, this.some, this.no, this.hitRate, this.comment);
  final int count, yes, some, no;
  final int? hitRate;
  final String comment;

  factory DiaryStats.fromJson(Map<String, dynamic> j) => DiaryStats(_i(j['count']), _i(j['yes']), _i(j['some']),
      _i(j['no']), (j['hit_rate'] as num?)?.toInt(), j['comment'] as String);
}

class Diary {
  const Diary(this.month, this.today, this.todayEntry, this.entries, this.stats, this.allStats, this.streak);
  final String month, today;
  final DiaryEntry? todayEntry;
  final List<DiaryEntry> entries;
  final DiaryStats stats, allStats;
  final int streak;

  factory Diary.fromJson(Map<String, dynamic> j) => Diary(
        j['month'] as String,
        j['today'] as String,
        j['today_entry'] == null ? null : DiaryEntry.fromJson(_m(j['today_entry'])),
        _l(j['entries']).map(DiaryEntry.fromJson).toList(),
        DiaryStats.fromJson(_m(j['stats'])),
        DiaryStats.fromJson(_m(j['all_stats'])),
        _i(j['streak']),
      );
}

// ---------- 좋은 날 고르기 (GET /profiles/{id}/taeil) ----------

/// 서버 rules/taeil.json 의 purposes 와 같은 순서
const taeilPurposes = [
  ('move', '이사·입주'),
  ('contract', '계약·매매'),
  ('interview', '면접·시험'),
  ('date', '데이트·고백'),
  ('wedding', '결혼·상견례'),
  ('opening', '개업·창업'),
  ('travel', '여행·출장'),
];

class TaeilDay {
  const TaeilDay({
    required this.date,
    required this.weekday,
    required this.lunar,
    required this.son,
    required this.ganzhi,
    required this.tenGod,
    required this.score,
    required this.grade,
    required this.good,
    required this.bad,
    this.rank,
    this.reason,
  });
  final String date, weekday, lunar, ganzhi, tenGod, grade;
  final bool son;
  final int score;
  final List<String> good, bad;
  final int? rank;
  final String? reason;

  DateTime get dateTime => DateTime.parse(date);

  factory TaeilDay.fromJson(Map<String, dynamic> j) => TaeilDay(
        date: j['date'] as String,
        weekday: j['weekday'] as String,
        lunar: j['lunar'] as String? ?? '',
        son: j['son'] as bool? ?? false,
        ganzhi: j['ganzhi'] as String,
        tenGod: j['ten_god'] as String,
        score: _i(j['score']),
        grade: j['grade'] as String,
        good: ((j['good'] as List?) ?? const []).cast<String>(),
        bad: ((j['bad'] as List?) ?? const []).cast<String>(),
        rank: (j['rank'] as num?)?.toInt(),
        reason: j['reason'] as String?,
      );
}

class Taeil {
  const Taeil(this.purpose, this.label, this.start, this.end, this.days, this.best, this.avoid, this.tip, this.notice);
  final String purpose, label, start, end, tip, notice;
  final List<TaeilDay> days, best, avoid;

  factory Taeil.fromJson(Map<String, dynamic> j) => Taeil(
        j['purpose'] as String,
        j['label'] as String,
        j['start'] as String,
        j['end'] as String,
        _l(j['days']).map(TaeilDay.fromJson).toList(),
        _l(j['best']).map(TaeilDay.fromJson).toList(),
        _l(j['avoid']).map(TaeilDay.fromJson).toList(),
        j['tip'] as String? ?? '',
        j['notice'] as String? ?? '',
      );
}

// ---------- 이번 주 순위 (GET /zodiac/weekly) ----------

class WeeklyRank {
  const WeeklyRank(this.rank, this.name, this.key, this.score, this.tier, this.line, this.bestWeekday, this.grades);
  final int rank, score;
  final String name, tier, line, bestWeekday;
  final String key; // 띠는 지지 한 글자(자·축…), 별자리는 영문 코드(aries…)
  final List<String> grades;

  factory WeeklyRank.fromJson(Map<String, dynamic> j) => WeeklyRank(
        _i(j['rank']),
        j['name'] as String,
        (j['branch'] ?? j['sign']) as String,
        _i(j['score']),
        j['tier'] as String,
        j['line'] as String,
        j['best_weekday'] as String,
        ((j['grades'] as List?) ?? const []).cast<String>(),
      );
}

class ZodiacWeekly {
  const ZodiacWeekly(this.week, this.start, this.end, this.tti, this.stars, this.notice);
  final String week, start, end, notice;
  final List<WeeklyRank> tti, stars;

  factory ZodiacWeekly.fromJson(Map<String, dynamic> j) => ZodiacWeekly(
        j['week'] as String,
        j['start'] as String,
        j['end'] as String,
        _l(j['tti']).map(WeeklyRank.fromJson).toList(),
        _l(j['stars']).map(WeeklyRank.fromJson).toList(),
        j['notice'] as String? ?? '',
      );
}

// ---------- 소원·부적 (GET /wishes/board) ----------

class WishSeason {
  const WishSeason(this.id, this.title, this.banner, this.category);
  final String id, title, banner, category;
  factory WishSeason.fromJson(Map<String, dynamic> j) =>
      WishSeason(j['id'] as String, j['title'] as String, j['banner'] as String? ?? '', j['category'] as String);
}

class CharmDesign {
  const CharmDesign(this.id, this.label, this.symbol, this.price, this.desc, this.seasonal);
  final String id, label, symbol, desc;
  final int price;
  final bool seasonal;
  factory CharmDesign.fromJson(Map<String, dynamic> j) => CharmDesign(j['id'] as String, j['label'] as String,
      j['symbol'] as String, _i(j['price']), j['desc'] as String? ?? '', j['seasonal'] as bool? ?? false);
}

class CharmColor {
  const CharmColor(this.id, this.label, this.hex);
  final String id, label, hex;
  int get argb => 0xFF000000 | int.parse(hex.replaceFirst('#', ''), radix: 16);
  factory CharmColor.fromJson(Map<String, dynamic> j) =>
      CharmColor(j['id'] as String, j['label'] as String, j['hex'] as String);
}

class Wish {
  const Wish({
    required this.id,
    required this.category,
    required this.categoryLabel,
    required this.text,
    required this.design,
    required this.designLabel,
    required this.symbol,
    required this.colorHex,
    required this.points,
    required this.blessing,
    required this.fulfilled,
    required this.createdAt,
  });
  final String id, category, categoryLabel, text, design, designLabel, symbol, colorHex, blessing;
  final int points;
  final bool fulfilled;
  final DateTime createdAt;
  int get argb => 0xFF000000 | int.parse(colorHex.replaceFirst('#', ''), radix: 16);

  factory Wish.fromJson(Map<String, dynamic> j) => Wish(
        id: j['id'] as String,
        category: j['category'] as String,
        categoryLabel: j['category_label'] as String,
        text: j['text'] as String,
        design: j['design'] as String,
        designLabel: j['design_label'] as String,
        symbol: j['symbol'] as String,
        colorHex: j['color_hex'] as String,
        points: _i(j['points']),
        blessing: j['blessing'] as String,
        fulfilled: j['fulfilled'] as bool? ?? false,
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      );
}

class WishBoard {
  const WishBoard({
    required this.season,
    required this.categories,
    required this.designs,
    required this.colors,
    required this.maxText,
    required this.todayLeft,
    required this.todayCount,
    required this.seasonCount,
    required this.fulfilledCount,
    required this.balance,
    required this.mine,
    required this.notice,
  });
  final WishSeason season;
  final List<(String, String)> categories;
  final List<CharmDesign> designs;
  final List<CharmColor> colors;
  final int maxText, todayLeft, todayCount, seasonCount, fulfilledCount, balance;
  final List<Wish> mine;
  final String notice;

  factory WishBoard.fromJson(Map<String, dynamic> j) => WishBoard(
        season: WishSeason.fromJson(_m(j['season'])),
        categories: [for (final c in _l(j['categories'])) (c['id'] as String, c['label'] as String)],
        designs: _l(j['designs']).map(CharmDesign.fromJson).toList(),
        colors: _l(j['colors']).map(CharmColor.fromJson).toList(),
        maxText: _i(j['max_text']),
        todayLeft: _i(j['today_left']),
        todayCount: _i(j['today_count']),
        seasonCount: _i(j['season_count']),
        fulfilledCount: _i(j['fulfilled_count']),
        balance: _i(j['balance']),
        mine: _l(j['mine']).map(Wish.fromJson).toList(),
        notice: j['notice'] as String? ?? '',
      );
}
