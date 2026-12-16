"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { createContext, useContext, useEffect, useState } from "react";
import { api, clearTokens, hasToken } from "@/lib/api";

type Me = { id: string; email: string; role: string };
const MeContext = createContext<Me | null>(null);
export const useMe = () => useContext(MeContext);

const NAV = [
  { href: "/", label: "현황" },
  { href: "/users", label: "회원" },
  { href: "/billing", label: "매출·결제" },
  { href: "/billing/settings", label: "결제 설정" },
  { href: "/ounwan", label: "오운완 이벤트" },
  { href: "/partners", label: "추천·제휴 링크" },
  { href: "/business", label: "사업자 정보·약관" },
  { href: "/ai", label: "AI 상담" },
  { href: "/contents/review", label: "문장 검수" },
  { href: "/contents", label: "운세 문장" },
  { href: "/contents/coverage", label: "문장 현황표" },
  { href: "/notices", label: "공지" },
  { href: "/faqs", label: "자주 묻는 질문" },
  { href: "/inquiries", label: "1:1 문의" },
  { href: "/audit", label: "작업 기록" },
];

export default function Shell({ children }: { children: React.ReactNode }) {
  const path = usePathname();
  const router = useRouter();
  const [me, setMe] = useState<Me | null>(null);
  const isLogin = path === "/login" || path === "/login/";

  useEffect(() => {
    if (isLogin) return;
    if (!hasToken()) {
      router.replace("/login");
      return;
    }
    api<Me>("/admin/me")
      .then(setMe)
      .catch(() => {
        clearTokens();
        router.replace("/login");
      });
  }, [isLogin, router]);

  if (isLogin) return <>{children}</>;
  if (!me) return <div className="center muted">불러오는 중…</div>;

  return (
    <MeContext.Provider value={me}>
      <div className="layout">
        <nav className="side">
          <div className="brand">사주앱 운영자</div>
          {NAV.map((n) => (
            <Link key={n.href} href={n.href} className={(path.replace(/\/$/, "") || "/") === n.href ? "active" : ""}>
              {n.label}
            </Link>
          ))}
          <div className="side-foot">
            <div className="muted small">{me.email}</div>
            <button
              className="link"
              onClick={() => {
                clearTokens();
                router.replace("/login");
              }}
            >
              로그아웃
            </button>
          </div>
        </nav>
        <main className="main">{children}</main>
      </div>
    </MeContext.Provider>
  );
}
