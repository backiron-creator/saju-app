import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saju_app/features/fortune/rest_card.dart';
import 'package:saju_app/models/models.dart';

import 'helpers.dart';

void main() {
  test('오늘의 쉼표: 오늘의 운세에만 있고 분야 6개', () {
    final f = Fortune.fromJson(fixture('fortune_day'));
    expect(f.rest, isNotNull);
    expect(f.rest!.items.map((i) => i.kind), ['food', 'trip', 'flight', 'exercise', 'book', 'movie']);
    expect(f.rest!.items[1].links, hasLength(2)); // 여행: 가볼 만한 곳·숙소
    expect(Fortune.fromJson(fixture('fortune_week')).rest, isNull);
  });

  testWidgets('버튼을 누르면 서버가 준 주소를 열고, 제휴 링크엔 제휴 표시', (tester) async {
    final f = Fortune.fromJson(fixture('fortune_day'));
    final r = f.rest!;
    final sponsored = RestPick(r.mood, r.title, r.headline, r.rest, [
      RestItem('flight', '멀리 떠난다면', '후쿠오카', '가까워요.',
          const [RestLink('항공권 보기', 'https://partner.example.com/FUK', true)]),
    ], '일부 링크는 제휴 링크예요.');
    final opened = <String>[];
    Future<void> open(BuildContext _, String url) async => opened.add(url);

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: RestCard(r: r, open: open)))));
    expect(find.text(r.title), findsOneWidget);
    expect(find.text(r.items.first.pick), findsOneWidget);
    expect(find.textContaining('제휴'), findsNothing);
    await tester.tap(find.text('근처 맛집 찾기'));
    expect(opened.single, r.items.first.links.first.url);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RestCard(r: sponsored, open: open))));
    expect(find.text('항공권 보기 · 제휴'), findsOneWidget);
    expect(find.text('일부 링크는 제휴 링크예요.'), findsOneWidget);
  });
}
