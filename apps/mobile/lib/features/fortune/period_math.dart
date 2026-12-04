import '../../models/models.dart';

const _wd = ['월', '화', '수', '목', '금', '토', '일'];

/// 기준 날짜를 기간 단위로 앞뒤로 옮긴다(월·연은 1일로 맞춰 날수 차이를 피함)
DateTime shiftPeriod(Period p, DateTime d, int step) => switch (p) {
      Period.day => DateTime(d.year, d.month, d.day + step),
      Period.week => DateTime(d.year, d.month, d.day + 7 * step),
      Period.month => DateTime(d.year, d.month + step, 1),
      Period.year => DateTime(d.year + step, 1, 1),
    };

DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

String periodLabel(Period p, DateTime d) {
  switch (p) {
    case Period.day:
      return '${d.month}월 ${d.day}일 (${_wd[d.weekday - 1]})';
    case Period.week:
      final a = mondayOf(d), b = a.add(const Duration(days: 6));
      return a.month == b.month
          ? '${a.month}월 ${a.day}일 ~ ${b.day}일'
          : '${a.month}월 ${a.day}일 ~ ${b.month}월 ${b.day}일';
    case Period.month:
      return '${d.year}년 ${d.month}월';
    case Period.year:
      return '${d.year}년';
  }
}

String weekdayKo(DateTime d) => _wd[d.weekday - 1];

/// 지금 보는 기간이 '오늘'을 포함하는지
bool isCurrentPeriod(Period p, DateTime d, DateTime today) => switch (p) {
      Period.day => d == today,
      Period.week => mondayOf(d) == mondayOf(today),
      Period.month => d.year == today.year && d.month == today.month,
      Period.year => d.year == today.year,
    };

/// 같은 기간을 가리키면 같은 날짜가 되도록(캐시 키를 맞추려고) 기준 날짜를 정리
DateTime normalize(Period p, DateTime d, DateTime today) {
  if (isCurrentPeriod(p, d, today)) return today;
  return switch (p) {
    Period.day => d,
    Period.week => mondayOf(d),
    Period.month => DateTime(d.year, d.month, 1),
    Period.year => DateTime(d.year, 1, 1),
  };
}
