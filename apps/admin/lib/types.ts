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
