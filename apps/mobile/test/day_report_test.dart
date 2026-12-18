import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saju_app/features/fortune/day_report.dart';
import 'package:saju_app/models/models.dart';

import 'helpers.dart';

void main() {
  test('오늘의 운세 보고서: 한줄·밀/쉴/피할 것·시간대 3개·앞뒤 닷새·학업·행운 음식/코디', () {
    final f = Fortune.fromJson(fixture('fortune_day'));
    expect(f.line, isNotNull);
    expect(f.acts.map((a) => a.kind), ['push', 'rest', 'avoid']);
    expect(f.times.map((t) => t.slot), ['morning', 'afternoon', 'night']);
    expect(f.around.map((a) => a.offset), [-2, -1, 0, 1, 2]);
    expect(f.section('study'), isNotNull);
    expect(f.lucky!.food, isNotNull);
    expect(f.lucky!.outfit, isNotNull);
    final week = Fortune.fromJson(fixture('fortune_week'));
    expect(week.line, isNull);
    expect(week.times, isEmpty);
  });

  testWidgets('보고서 카드가 차례로 나온다', (tester) async {
    final f = Fortune.fromJson(fixture('fortune_day'));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: DayReport(f: f, isToday: true)))));
    expect(find.text(f.line!), findsOneWidget);
    for (final k in ['day_line', 'day_radar', 'day_around', 'day_acts', 'day_times']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    expect(find.text('오늘'), findsOneWidget);
    expect(find.text('오늘 피할 것'), findsOneWidget);
    expect(find.text(f.times.last.text!), findsOneWidget);
  });
}
