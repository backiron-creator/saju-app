// 문장 검수 화면에서 쓰는 묶음 이름과 자동 점검.
// 묶음 = 분류 + 키 앞부분(첫 ':' 앞). 예: fortune/tti → 띠 운세

export interface ReviewGroup {
  category: string;
  prefix: string;
  draft: number;
  reviewed: number;
  published: number;
  keys: number;
  live_keys: number;
}

// [메뉴, 묶음 이름, 키 모양 설명]
const LABELS: Record<string, [string, string, string?]> = {
  daily: ["오늘의 운세", "오늘의 운세", "기간:십성:분야:등급:변형"],
  weekly: ["오늘의 운세", "주간 운세", "기간:분야:등급:변형"],
  destiny_season: ["타고난 운명", "태어난 계절", "destiny_season:월지:변형"],
  destiny_stone: ["타고난 운명", "탄생석", "destiny_stone:양력 달:변형"],
  destiny_past: ["타고난 운명", "전생 이야기", "destiny_past:일간:변형"],
  destiny_bok: ["타고난 운명", "타고난 복", "destiny_bok:일간:변형"],
  destiny_salpuri: ["타고난 운명", "살풀이", "destiny_salpuri:신살:변형"],
  simple_compat: ["궁합", "가볍게 보는 궁합(띠·별자리·혈액형)", "simple_compat:종류:갈래:변형"],
  daily_line: ["오늘의 운세", "한줄 운세", "daily_line:십성:총운 등급:변형"],
  daily_act: ["오늘의 운세", "밀 것·쉴 것·피할 것", "daily_act:십성:push|rest|avoid:변형"],
  daily_time: ["오늘의 운세", "시간대(오전·오후·밤)", "daily_time:시주 십성:등급:변형"],

  yearly: ["신년운세", "분야별 풀이", "yearly:십성:분야:등급:변형"],
  yearly_month: ["신년운세", "달별 풀이", "yearly_month:십성:등급:변형"],
  yearly_theme: ["신년운세", "한 해 주제", "yearly_theme:십성:변형"],
  ny_best: ["신년운세", "가장 좋은 것", "ny_best:분야:변형"],
  ny_caution: ["신년운세", "주의할 것", "ny_caution:분야:변형"],
  ny_advice: ["신년운세", "올해의 조언", "ny_advice:십성:총운 등급:변형"],
  ny_head: ["신년운세", "분야별 총평 머리말", "ny_head:분야:등급"],
  ny_ftip: ["신년운세", "분야별 조언", "ny_ftip:분야:등급:변형"],
  ny_frel: ["신년운세", "분야별 합·충", "ny_frel:분야:관계"],
  ny_study: ["신년운세", "학업·시험", "ny_study:십성:등급"],
  ny_mfield: ["신년운세", "달별 분야 풀이", "ny_mfield:분야:십성:등급:변형"],
  ny_mtip: ["신년운세", "달별 조언(12신살)", "ny_mtip:분야:신살"],
  ny_mrel: ["신년운세", "달별 합·충", "ny_mrel:관계"],
  newyear_rel: ["신년운세", "올해 합·충", "newyear_rel:관계"],
  newyear_sal12: ["신년운세", "올해 12신살", "newyear_sal12:신살"],
  newyear_stage12: ["신년운세", "올해 12운성", "newyear_stage12:운성"],
  newyear_guin: ["신년운세", "올해 귀인", "newyear_guin:귀인"],

  tojeong_base: ["토정비결", "괘 총평", "tojeong_base:괘:변형"],
  tojeong_end: ["토정비결", "마무리 말", "tojeong_end:괘:변형"],
  tojeong_season: ["토정비결", "계절별 풀이", "tojeong_season:괘:계절:변형"],
  tojeong_srel: ["토정비결", "계절 기운 관계", "tojeong_srel:계절:관계"],
  tojeong_stip: ["토정비결", "계절 조언", "tojeong_stip:계절:변형"],
  tojeong_mopen: ["토정비결", "달별 여는 말", "tojeong_mopen:변형"],
  tojeong_mon: ["토정비결", "달별 풀이", "tojeong_mon:관계:변형"],
  tojeong_field: ["토정비결", "분야별 풀이", "tojeong_field:분야:변형"],
  tojeong_fmid: ["토정비결", "분야 사이 이음말", "tojeong_fmid:변형"],

  saju_dm: ["사주 풀이", "일간(나를 뜻하는 글자)", "saju_dm:일간"],
  saju_dayb: ["사주 풀이", "일지", "saju_dayb:지지"],
  saju_el: ["사주 풀이", "오행 강약", "saju_el:강함/부족:오행"],
  saju_strength: ["사주 풀이", "신강·신약", "saju_strength:세기"],
  saju_yong: ["사주 풀이", "용신", "saju_yong:오행"],
  saju_gyeok: ["사주 풀이", "격국", "saju_gyeok:격"],
  saju_tg: ["사주 풀이", "십성 발달·부족", "saju_tg:발달/부족:십성"],
  saju_sal: ["사주 풀이", "신살", "saju_sal:신살"],
  saju_stage: ["사주 풀이", "인생 시기별", "saju_stage:시기:십성"],
  saju_stage2: ["사주 풀이", "인생 흐름 요약", "saju_stage2:십성"],
  saju_daeun: ["사주 풀이", "대운", "saju_daeun:십성"],
  saju_year: ["사주 풀이", "세운(올해)", "saju_year:십성"],
  saju_month: ["사주 풀이", "달별 세운", "saju_month:십성"],
  saju_rel: ["사주 풀이", "합·충", "saju_rel:관계"],
  saju_easy: ["사주 풀이", "재미로 보는 사주", "saju_easy:시기:십성"],
  saju_pos: ["사주 풀이", "여덟 글자 자리별", "saju_pos:자리:십성"],

  lifetime_dm: ["평생운세", "타고난 성품", "lifetime_dm:일간"],
  lifetime_el: ["평생운세", "오행 많고 적음", "lifetime_el:많음/적음:오행"],
  lifetime_field: ["평생운세", "분야별", "lifetime_field:분야:정도"],
  lifetime_love: ["평생운세", "연애·결혼", "lifetime_love:십성 묶음"],
  lifetime_health: ["평생운세", "건강", "lifetime_health:오행"],
  lifetime_daeun: ["평생운세", "대운 흐름", "lifetime_daeun:십성:등급"],

  tarot: ["타로", "카드 풀이", "tarot:카드:정/역:변형"],
  tti: ["띠·별자리", "띠 운세", "tti:띠:등급:변형"],
  star: ["띠·별자리", "별자리 운세", "star:별자리:등급:변형"],
  dream: ["꿈해몽", "꿈 풀이", "dream:갈래:꿈"],
};

export const MENU_ORDER = ["오늘의 운세", "신년운세", "토정비결", "사주 풀이", "평생운세", "타로", "띠·별자리", "꿈해몽", "기타"];

export function groupId(g: { category: string; prefix: string }) {
  return `${g.category}/${g.prefix}`;
}

export function groupLabel(prefix: string): { menu: string; name: string; shape?: string } {
  const l = LABELS[prefix];
  return l ? { menu: l[0], name: l[1], shape: l[2] } : { menu: "기타", name: prefix };
}

// 자동 점검. 막지는 않고 눈여겨볼 곳만 알려 준다.
const SURE = ["반드시", "무조건", "틀림없이", "100%", "절대로", "확실히"];
const ADVICE = ["주식", "코인", "가상화폐", "투자하세요", "진단", "처방", "약을 끊", "소송"];
const PERIOD_WORDS = ["오늘", "이번 주", "이번 달", "올해", "내일"];

export function lint(key: string, body: string, avgLen: number, dupKeys: string[]): string[] {
  const out: string[] = [];
  const t = body.trim();
  if (!t) return ["문장이 비어 있어요."];
  const sure = SURE.filter((w) => t.includes(w));
  if (sure.length) out.push(`단정하는 말: ${sure.join(", ")}`);
  const adv = ADVICE.filter((w) => t.includes(w));
  if (adv.length) out.push(`의료·투자·법률 조언처럼 읽힐 수 있는 말: ${adv.join(", ")}`);
  // 오늘의 운세 문장은 월간·연간이 빌려 쓰므로 기간 표현을 넣지 않는다
  if (key.startsWith("daily:")) {
    const p = PERIOD_WORDS.filter((w) => t.includes(w));
    if (p.length) out.push(`월간·연간에도 쓰이는 문장인데 기간 표현이 있어요: ${p.join(", ")}`);
  }
  if (/[{}]|TODO|XXX|\?\?/.test(t)) out.push("채우지 않은 자리 표시({ }, TODO 등)가 남아 있어요.");
  if (/[A-Za-z]{2,}/.test(t)) out.push("영어 글자가 들어 있어요.");
  if (/ {2,}/.test(body)) out.push("띄어쓰기가 두 칸인 곳이 있어요.");
  if (!/[.!?…)」"'요다]$/.test(t)) out.push("문장이 마침표 없이 끝나요.");
  if (avgLen > 0 && t.length < avgLen * 0.5) out.push(`같은 묶음 평균(${Math.round(avgLen)}자)보다 많이 짧아요.`);
  if (dupKeys.length) out.push(`같은 문장이 다른 키에도 있어요: ${dupKeys.slice(0, 3).join(", ")}`);
  return out;
}
