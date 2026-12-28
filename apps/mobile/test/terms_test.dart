import 'package:flutter_test/flutter_test.dart';
import 'package:saju_app/core/terms.dart';

List<String> names(String s) => [for (final (_, _, t) in findTerms(s)) t.name];

void main() {
  test('문장 속 용어만 찾고 보통 말은 건너뛴다', () {
    expect(names('천간의 나 자신(비겁) 기운이 더해져요'), ['천간', '비겁']);
    expect(names('나를 지지해 주는 사람과 공부를 곁에 두면'), isEmpty);
    expect(names('편관의 해에는 편관은 도전이에요'), ['편관']); // 같은 용어는 한 번만
    expect(names('어려운 과제와 상관없이 합이 좋아요'), isEmpty);
    expect(names('12운성과 신강을 봐요'), ['12운성', '신강']);
    expect(names('역마 기운이 함께해요'), ['역마살']);
  });

  test('용어 사전: 이름이 겹치지 않고 묶음이 모두 있다', () {
    expect({for (final t in sajuTerms) t.name}.length, sajuTerms.length);
    expect(sajuTerms.every((t) => termGroups.contains(t.group)), isTrue);
    expect(easyWith('정재'), '꾸준한 재물(정재)');
    expect(easyWith('없는말'), '없는말');
    expect(termOf('편관격')?.name, '격국');
  });
}
