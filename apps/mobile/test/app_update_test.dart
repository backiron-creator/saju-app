import 'package:flutter_test/flutter_test.dart';
import 'package:saju_app/core/app_update.dart';

void main() {
  test('version.json 을 읽고 새 번호인지 가린다', () {
    final i = UpdateInfo.fromJson({
      'build': 52,
      'apk_url': 'https://github.com/o/r/releases/download/android-alpha/saju-alpha.apk',
      'notes': ' 오늘의 쉼표 ',
    })!;
    expect(i.build, 52);
    expect(i.notes, '오늘의 쉼표');
    expect(isNewer(i, 51), isTrue);
    expect(isNewer(i, 52), isFalse);
    expect(isNewer(i, 60), isFalse);
  });

  test('이상한 파일은 무시한다', () {
    expect(UpdateInfo.fromJson(null), isNull);
    expect(UpdateInfo.fromJson({'build': 'x', 'apk_url': 'https://a/b.apk'}), isNull);
    expect(UpdateInfo.fromJson({'build': 3, 'apk_url': 'http://a/b.apk'}), isNull);
    expect(UpdateInfo.fromJson({'build': '7', 'apk_url': 'https://a/b.apk'})!.build, 7);
  });

  test('개발 빌드와 시험(테스트) 환경에서는 업데이트를 확인하지 않는다', () async {
    expect(selfUpdateEnabled, isFalse);
    expect(await checkForUpdate(), isNull);
  });
}
