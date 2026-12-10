"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { api } from "@/lib/api";
import { Stats } from "@/lib/types";

function Tile({ label, value, sub, href }: { label: string; value: number; sub?: string; href?: string }) {
  const body = (
    <>
      <div className="muted small">{label}</div>
      <div className="tile-num">{value.toLocaleString("ko-KR")}</div>
      {sub && <div className="muted small">{sub}</div>}
    </>
  );
  return <div className="tile">{href ? <Link href={href}>{body}</Link> : body}</div>;
}

export default function Dashboard() {
  const [s, setS] = useState<Stats | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    api<Stats>("/admin/stats").then(setS).catch((e) => setError((e as Error).message));
  }, []);

  if (error) return <p className="error">{error}</p>;
  if (!s) return <p className="muted">불러오는 중…</p>;

  const max = Math.max(1, ...s.signups_daily.map((d) => d.count));
  return (
    <div>
      <div className="head">
        <h1>현황</h1>
      </div>
      <p className="muted small">숫자는 이 화면을 연 때 기준이에요. 날짜는 한국 시간입니다.</p>

      <div className="tiles">
        <Tile label="회원" value={s.users.active} sub={`탈퇴 ${s.users.withdrawn} · 운영자 ${s.users.admins}`} href="/users" />
        <Tile label="오늘 가입" value={s.users.new_today} sub={`최근 7일 ${s.users.new_7d}`} />
        <Tile label="출생 프로필" value={s.profiles} />
        <Tile label="궁합 결과" value={s.compatibility} />
        <Tile label="보관함 저장" value={s.saved} />
        <Tile label="답변 대기 문의" value={s.inquiries_open} href="/inquiries" />
      </div>

      <h3>최근 14일 가입</h3>
      <div className="bars card">
        {s.signups_daily.map((d) => (
          <div key={d.date} className="bar" title={`${d.date} · ${d.count}명`}>
            <span className="bar-n small">{d.count || ""}</span>
            <span className="bar-fill" style={{ height: `${(d.count / max) * 100}%` }} />
            <span className="bar-d small muted">{d.date.slice(5).replace("-", "/")}</span>
          </div>
        ))}
      </div>

      <h3>운세 문장</h3>
      <p>
        게시 {s.contents.published.toLocaleString("ko-KR")} · 검수 {s.contents.reviewed.toLocaleString("ko-KR")} · 초안{" "}
        {s.contents.draft.toLocaleString("ko-KR")} <Link href="/contents/review">검수하기 →</Link> <Link href="/contents">문장 관리 →</Link>
      </p>
      <p className="muted small">게시된 자주 묻는 질문 {s.faqs_published}개</p>
    </div>
  );
}
