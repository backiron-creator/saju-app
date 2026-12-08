import 'package:flutter_test/flutter_test.dart';
import 'package:saju_app/app.dart';
import 'package:saju_app/features/fortune/fortune_screen.dart' show withParticle;
import 'package:saju_app/features/fortune/period_math.dart';
import 'package:saju_app/features/profile/birth_rules.dart';
import 'package:saju_app/features/start/start_screens.dart' show BirthDigitsFormatter, ageOn, parseBirthDigits;
import 'package:saju_app/models/models.dart';
import 'package:saju_app/state/providers.dart';

void main() {
  group('출생일 입력 범위', () {
    test('음력은 2050-11-18 까지', () {
      expect(checkBirthDate(lunar: true, y: 2050, m: 11, d: 18), isNull);
      expect(checkBirthDate(lunar: true, y: 2050, m: 11, d: 19), contains('2050년 11월 18일'));
      expect(checkBirthDate(lunar: true, y: 2050, m: 12, d: 1), isNotNull);
      expect(checkBirthDate(lunar: true, y: 1899, m: 12, d: 30), isNotNull);
    });
    test('음력 2월 30일은 화면에서 막지 않는다(서버가 판단)', () {
      expect(checkBirthDate(lunar: true, y: 1990, m: 2, d: 30), isNull);
    });
    test('양력은 그 달 날수까지', () {
      expect(checkBirthDate(lunar: false, y: 2000, m: 2, d: 29), isNull);
      expect(checkBirthDate(lunar: false, y: 1900, m: 2, d: 29), contains('28일'));
      expect(checkBirthDate(lunar: false, y: 2100, m: 12, d: 31), isNull);
      expect(checkBirthDate(lunar: false, y: 2101, m: 1, d: 1), isNotNull);
    });
  });

  test('만 14세 확인(생일 전날까지는 13세)', () {
    expect(ageOn(DateTime(2012, 12, 5), DateTime(2026, 12, 4)), 13);
    expect(ageOn(DateTime(2012, 12, 4), DateTime(2026, 12, 4)), 14);
  });

  group('로그인 상태별 이동', () {
    test('확인 전에는 스플래시', () {
      expect(authRedirect(AuthStatus.unknown, '/home', onboardingSeen: true), '/splash');
    });
    test('로그아웃: 처음이면 온보딩, 아니면 로그인. 약관은 볼 수 있음', () {
      expect(authRedirect(AuthStatus.signedOut, '/home', onboardingSeen: false), '/welcome');
      expect(authRedirect(AuthStatus.signedOut, '/home', onboardingSeen: true), '/login');
      expect(authRedirect(AuthStatus.signedOut, '/signup', onboardingSeen: true), isNull);
      expect(authRedirect(AuthStatus.signedOut, '/terms/privacy', onboardingSeen: true), isNull);
      expect(authRedirect(AuthStatus.signedOut, '/server', onboardingSeen: false), isNull);
    });
    test('로그인되면 시작 화면들은 프로필 확인(gate)으로', () {
      expect(authRedirect(AuthStatus.signedIn, '/login', onboardingSeen: true), '/gate');
      expect(authRedirect(AuthStatus.signedIn, '/splash', onboardingSeen: true), '/gate');
      expect(authRedirect(AuthStatus.signedIn, '/saju', onboardingSeen: true), isNull);
    });
  });

  group('운세 기간 이동', () {
    final today = DateTime(2026, 12, 4); // 금요일
    test('라벨', () {
      expect(periodLabel(Period.day, today), '12월 4일 (금)');
      expect(periodLabel(Period.week, today), '11월 30일 ~ 12월 6일');
      expect(periodLabel(Period.month, today), '2026년 12월');
    });
    test('월 이동은 1일 기준(31일 → 다음 달 넘침 없음)', () {
      expect(shiftPeriod(Period.month, DateTime(2026, 1, 31), 1), DateTime(2026, 2, 1));
      expect(shiftPeriod(Period.week, today, -1), DateTime(2026, 11, 27));
    });
    test('같은 기간이면 같은 기준 날짜', () {
      expect(normalize(Period.week, DateTime(2026, 11, 30), today), today);
      expect(normalize(Period.week, DateTime(2026, 11, 27), today), DateTime(2026, 11, 23));
      expect(normalize(Period.month, DateTime(2027, 1, 20), today), DateTime(2027, 1, 1));
    });
  });

  test('와/과', () {
    expect(withParticle('진'), '과');
    expect(withParticle('사'), '와');
  });

  test('서버 주소는 줄여 써도 /api/v1 까지 채운다', () {
    expect(normalizeApiBaseUrl('192.168.0.5:8000'), 'http://192.168.0.5:8000/api/v1');
    expect(normalizeApiBaseUrl(' https://saju.example.com/ '), 'https://saju.example.com/api/v1');
    expect(normalizeApiBaseUrl('http://10.0.2.2:8000/api/v1/'), 'http://10.0.2.2:8000/api/v1');
    expect(normalizeApiBaseUrl('  '), '');
  });

  test('가입 생년월일: 숫자만 넣으면 점이 찍히고, 없는 날짜는 거른다', () {
    TextEditingValue type(String t) =>
        BirthDigitsFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: t));
    expect(type('1990').text, '1990');
    expect(type('19900').text, '1990.0');
    expect(type('19900515').text, '1990.05.15');
    expect(type('1990-05-15').text, '1990.05.15');
    expect(type('199005151234').text, '1990.05.15');
    expect(parseBirthDigits('1990.05.15'), DateTime(1990, 5, 15));
    expect(parseBirthDigits('19900230'), isNull);
    expect(parseBirthDigits('1990.05'), isNull);
    expect(parseBirthDigits('18991231'), isNull);
  });
}
