import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saju_app/features/start/start_screens.dart';

void main() {
  testWidgets('약관 본문(제목·목록·표·문단)을 위젯으로 그린다', (tester) async {
    const md = '# 제목\n\n## 제1조 (목적)\n문단 **굵게**\n\n- 하나\n1. 둘\n   - 하위\n\n| 받는 곳 | 항목 |\n| --- | --- |\n| Google | 토큰 |\n';
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: legalBlocks(md)))));
    expect(find.text('제1조 (목적)'), findsOneWidget);
    expect(find.text('•'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('·'), findsOneWidget);
    expect(find.textContaining('Google', findRichText: true), findsOneWidget);
    expect(find.textContaining('굵게', findRichText: true), findsOneWidget);
  });
}
