// 간지 표기 도우미: 한자, 오행, 색. 계산은 하지 않는다(표시만).
import 'package:material_ui/material_ui.dart';

const stemHanja = {
  '갑': '甲', '을': '乙', '병': '丙', '정': '丁', '무': '戊',
  '기': '己', '경': '庚', '신': '辛', '임': '壬', '계': '癸',
};
const branchHanja = {
  '자': '子', '축': '丑', '인': '寅', '묘': '卯', '진': '辰', '사': '巳',
  '오': '午', '미': '未', '신': '申', '유': '酉', '술': '戌', '해': '亥',
};

const _stemElement = {
  '갑': 'wood', '을': 'wood', '병': 'fire', '정': 'fire', '무': 'earth',
  '기': 'earth', '경': 'metal', '신': 'metal', '임': 'water', '계': 'water',
};
const _branchElement = {
  '인': 'wood', '묘': 'wood', '사': 'fire', '오': 'fire', '진': 'earth', '술': 'earth',
  '축': 'earth', '미': 'earth', '신': 'metal', '유': 'metal', '해': 'water', '자': 'water',
};

String stemElement(String s) => _stemElement[s] ?? 'earth';
String branchElement(String b) => _branchElement[b] ?? 'earth';

/// 간지 문자열(예: '갑자')의 한자
String ganzhiHanja(String g) =>
    g.length == 2 ? '${stemHanja[g[0]] ?? g[0]}${branchHanja[g[1]] ?? g[1]}' : g;

const elementOrder = ['wood', 'fire', 'earth', 'metal', 'water'];
const elementKo = {'wood': '목', 'fire': '화', 'earth': '토', 'metal': '금', 'water': '수'};
const elementHanja = {'wood': '木', 'fire': '火', 'earth': '土', 'metal': '金', 'water': '水'};

/// 계획서: 목 초록, 화 빨강, 토 노랑, 금 흰색, 수 검정(어두운 배경에서는 짙은 남색).
/// 색만으로 구분하지 않도록 늘 한자·한글 라벨을 함께 쓴다.
class ElementStyle {
  const ElementStyle(this.background, this.foreground, this.border);
  final Color background, foreground, border;
}

ElementStyle elementStyle(String element) => switch (element) {
      'wood' => const ElementStyle(Color(0xFF3FA472), Colors.white, Color(0xFF3FA472)),
      'fire' => const ElementStyle(Color(0xFFE2574C), Colors.white, Color(0xFFE2574C)),
      'earth' => const ElementStyle(Color(0xFFF5CD5B), Color(0xFF4A3A00), Color(0xFFE6B73E)),
      'metal' => const ElementStyle(Color(0xFFFFFFFF), Color(0xFF2B2540), Color(0xFFCFC8E6)),
      _ => const ElementStyle(Color(0xFF34406E), Colors.white, Color(0xFF34406E)), // water
    };

/// 일간 한 줄 설명(초안 · 전문가 검토 전). 성격 단정 대신 글자의 상징만 쓴다.
const dayMasterBlurb = {
  '갑': '큰 나무(甲木). 곧게 위로 자라는 기운을 상징해요.',
  '을': '풀과 덩굴(乙木). 부드럽게 휘며 뻗어 가는 기운을 상징해요.',
  '병': '태양(丙火). 밝고 널리 비추는 기운을 상징해요.',
  '정': '촛불·등불(丁火). 가까이를 따뜻하게 밝히는 기운을 상징해요.',
  '무': '큰 산과 넓은 땅(戊土). 묵직하게 버티는 기운을 상징해요.',
  '기': '논밭의 흙(己土). 받아들이고 길러 내는 기운을 상징해요.',
  '경': '바위와 무쇠(庚金). 단단하고 결단하는 기운을 상징해요.',
  '신': '보석과 다듬은 쇠(辛金). 섬세하고 예리한 기운을 상징해요.',
  '임': '큰 강과 바다(壬水). 넓게 흐르는 기운을 상징해요.',
  '계': '비와 이슬(癸水). 스며들어 적시는 기운을 상징해요.',
};

/// 다섯 기운이 뜻하는 힘(요약 칸에 쓰는 짧은 말). 열쇠는 한글 오행.
const elementPower = {'목': '시작하고 자라는 힘', '화': '드러내고 표현하는 힘', '토': '지키고 버티는 힘', '금': '맺고 끊는 힘', '수': '생각하고 흐르는 힘'};

const relationKo = {'self': '본인', 'family': '가족', 'friend': '친구', 'partner': '연인'};
const genderKo = {'male': '남', 'female': '여'};
const pillarKo = {'hour': '시주', 'day': '일주', 'month': '월주', 'year': '연주'};
