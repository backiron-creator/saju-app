// 출생정보 입력 범위. 엔진(packages/saju_engine)과 같은 값. 최종 판단은 서버가 한다.

const solarMin = (1900, 1, 1);
const solarMax = (2100, 12, 31);

/// 음력 라이브러리가 음력 2050-11-18(= 양력 2050-12-31)까지만 지원한다.
const lunarMax = (2050, 11, 18);

int daysInSolarMonth(int y, int m) => DateTime(y, m + 1, 0).day;

/// 입력이 맞으면 null, 아니면 화면에 보여 줄 문장
String? checkBirthDate({required bool lunar, required int y, required int m, required int d}) {
  if (lunar) {
    if (y < 1900 || (y, m, d) > lunarMax) {
      return '음력은 1900년 1월 1일부터 2050년 11월 18일까지만 입력할 수 있어요.';
    }
    if (d > 30) return '음력 한 달은 30일까지예요.';
    return null; // 그 달이 29일까지인지, 윤달이 있는지는 서버가 확인한다
  }
  if (y < solarMin.$1 || y > solarMax.$1) return '양력은 1900년부터 2100년까지 입력할 수 있어요.';
  if (d > daysInSolarMonth(y, m)) return '$y년 $m월은 ${daysInSolarMonth(y, m)}일까지예요.';
  return null;
}

extension on (int, int, int) {
  bool operator >(( int, int, int) o) =>
      $1 != o.$1 ? $1 > o.$1 : ($2 != o.$2 ? $2 > o.$2 : $3 > o.$3);
}

String two(int n) => n.toString().padLeft(2, '0');
String ymdOf(int y, int m, int d) => '$y-${two(m)}-${two(d)}';
