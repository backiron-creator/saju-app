export type ContentStatus = "draft" | "reviewed" | "published";

export interface Content {
  id: number;
  category: string;
  key: string;
  body: string;
  status: ContentStatus;
  version: number;
  updated_by: string | null;
  updated_at: string;
}

export interface Page<T> {
  items: T[];
  total: number;
  page: number;
  size: number;
}

export interface Notice {
  id: number;
  title: string;
  body: string;
  pinned: boolean;
  published: boolean;
  created_by: string | null;
  created_at: string;
}

export interface AuditLog {
  id: number;
  admin_id: string;
  admin_email: string | null;
  action: string;
  target_type: string;
  target_id: string;
  created_at: string;
}

export interface FortuneRules {
  version: string;
  category: string;
  fields: string[];
  ten_gods: string[];
  grades: string[];
  periods: Record<string, string>; // day → daily …
}

export const STATUS_LABEL: Record<ContentStatus, string> = {
  draft: "초안",
  reviewed: "검수 완료",
  published: "게시 중",
};

export const PERIOD_LABEL: Record<string, string> = {
  daily: "오늘",
  weekly: "주간",
  monthly: "월간",
  yearly: "연간",
};

export function fmtTime(iso: string) {
  return new Date(iso).toLocaleString("ko-KR", {
    timeZone: "Asia/Seoul",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  });
}

export interface Faq {
  id: number;
  category: string;
  question: string;
  answer: string;
  sort_order: number;
  published: boolean;
  updated_at: string;
}

export const FAQ_CATEGORIES = ["계정", "사주·운세", "궁합", "보관함", "기타"];

export interface Inquiry {
  id: number;
  category: string;
  title: string;
  body: string;
  status: "open" | "answered";
  answer: string | null;
  answered_at: string | null;
  created_at: string;
  user_email: string | null;
  user_status: string | null;
}

export interface UserBrief {
  id: string;
  email: string;
  status: "active" | "withdrawn";
  role: "user" | "admin";
  created_at: string;
  withdrawn_at: string | null;
  profile_count: number;
}

export interface UserDetail extends UserBrief {
  profiles: { id: string; nickname: string; relation: string; hour_unknown: boolean; created_at: string }[];
  consents: { kind: string; version: string; agreed_at: string }[];
  counts: { compat: number; saved: number; inquiries: number; inquiries_open: number };
}

export interface Stats {
  users: { active: number; withdrawn: number; admins: number; new_today: number; new_7d: number };
  profiles: number;
  compatibility: number;
  saved: number;
  inquiries_open: number;
  faqs_published: number;
  contents: { draft: number; reviewed: number; published: number };
  signups_daily: { date: string; count: number }[];
}

export const RELATION_LABEL: Record<string, string> = { self: "본인", family: "가족", friend: "친구", partner: "연인" };
export const CONSENT_LABEL: Record<string, string> = {
  terms: "이용약관",
  privacy: "개인정보 처리방침",
  marketing: "마케팅 수신",
  ai_transfer: "AI 상담 국외 이전",
};

// ---------- 유료화(포인트) ----------

export type Purchase = {
  id: string;
  user_id: string | null;
  email: string | null;
  store: "google" | "test";
  product_id: string;
  order_id: string | null;
  points: number;
  price_krw: number;
  status: "paid" | "refunded";
  refund_reason: string | null;
  refunded_at: string | null;
  refund_krw?: number | null; // 돌려준 금액(부분 환불이면 결제 금액보다 적음)
  refund_points?: number | null; // 회수한 포인트
  created_at: string;
};

/** 환불 정책 3-2 제안값: 결제 금액 × 남은 유료 포인트 / 받은 포인트 */
export type RefundQuote = { price_krw: number; points: number; left_points: number; refund_krw: number };

export type DayRevenue = {
  date: string;
  count: number;
  amount: number;
  refund_count: number;
  refund_amount: number;
  net: number;
};

export type BillingSummary = {
  today: DayRevenue;
  month: { amount: number; refund_amount: number; net: number; count: number };
  all_time: { gross: number; refunded: number; net: number };
  unlocks: Record<string, number>;
  daily: DayRevenue[];
  store_ready: boolean;
  store_problem: string | null;
  note: string;
};

export type BillingSettings = {
  products: { id: string; points: number; price_krw: number; label: string; badge?: string }[];
  items: Record<string, { label: string; price: number; per: string }>;
  bonus: {
    welcome: number;
    attendance: number;
    streak_every: number;
    streak_bonus: number;
    invite_inviter: number;
    invite_invitee: number;
    invite_monthly_cap: number;
    invite_days: number;
  };
  paywall: "off" | "admin" | "on";
};

export type Ledger = { kind: string; points: number; memo: string; created_at: string };

export type AdminWallet = {
  balance: number;
  paid: number;
  bonus: number;
  history: Ledger[];
  unlocks: { item: string; label: string; price: number; created_at: string }[];
  purchases: Purchase[];
};

export const ITEM_LABEL: Record<string, string> = {
  newyear: "신년 깊게",
  tojeong: "토정비결",
  reading: "자세한 풀이",
  lifetime: "평생운세",
  compat: "궁합 자세히",
  tarot_deep: "켈틱 크로스 타로",
};

export const won = (n: number) => `${n.toLocaleString("ko-KR")}원`;

// ---------- AI 사주 상담 ----------

export type AiMode = "off" | "admin" | "beta" | "on";

export interface AiSettings {
  mode: AiMode;
  price: number;
  daily_limit: number;
  free_questions: number;
  total_daily_limit: number;
  testers: string[];
  total_today: number;
  ready: boolean;
  model: string;
}

export interface AiUsageDay {
  date: string;
  questions: number;
  refused: number;
  users: number;
  points: number;
  tokens: number;
  cost_usd: number;
}

export interface AiUsage extends AiSettings {
  days: AiUsageDay[];
  total: { questions: number; points: number; cost_usd: number; chats: number };
}

export type OunwanMilestone = { days: number; points: number };
export type OunwanSettings = {
  enabled: boolean;
  title: string;
  start: string | null;
  end: string | null;
  milestones: OunwanMilestone[];
  repeat: boolean;
  month_goal_days: number;
  month_goal_points: number;
};
export type OunwanAdmin = {
  settings: OunwanSettings;
  active: boolean;
  today: string;
  daily: { date: string; total: number; fortune: number }[];
  month_points: Record<string, { points: number; count: number }>;
};
