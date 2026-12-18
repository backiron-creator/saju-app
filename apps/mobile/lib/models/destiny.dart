// 타고난 운명·액운 방지(GET /profiles/{id}/destiny). 문장(text)은 게시 전이면 null.

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _l(Object? v) => v == null ? const [] : (v as List).map(_m).toList();

class Destiny {
  const Destiny({
    required this.seasonName,
    required this.seasonBranch,
    this.seasonText,
    required this.stoneName,
    required this.stoneMonth,
    this.stoneText,
    this.pastText,
    required this.guin,
    this.bokText,
    required this.salpuri,
    required this.numbers,
    required this.numbersNote,
    required this.notice,
  });
  final String seasonName, seasonBranch, stoneName, numbersNote, notice;
  final int stoneMonth;
  final String? seasonText, stoneText, pastText, bokText;
  final List<String> guin;
  final List<({String name, String where, String? text})> salpuri;
  final List<int> numbers;

  factory Destiny.fromJson(Map<String, dynamic> j) {
    final season = _m(j['season']), stone = _m(j['stone']), bok = _m(j['bok']), nums = _m(j['numbers']);
    return Destiny(
      seasonName: season['name'] as String,
      seasonBranch: season['branch'] as String,
      seasonText: season['text'] as String?,
      stoneName: stone['name'] as String,
      stoneMonth: (stone['month'] as num).toInt(),
      stoneText: stone['text'] as String?,
      pastText: _m(j['past'])['text'] as String?,
      guin: [for (final g in bok['guin'] as List) '$g'],
      bokText: bok['text'] as String?,
      salpuri: [
        for (final s in _l(j['salpuri'])) (name: s['name'] as String, where: s['where'] is List ? (s['where'] as List).join('·') : '${s['where']}', text: s['text'] as String?)
      ],
      numbers: [for (final n in nums['numbers'] as List) (n as num).toInt()],
      numbersNote: nums['note'] as String? ?? '',
      notice: j['notice'] as String? ?? '',
    );
  }
}
