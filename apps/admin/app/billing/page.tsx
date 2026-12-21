"use client";

import Link from "next/link";
import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/api";
import { BillingSummary, ITEM_LABEL, Page, Purchase, RefundQuote, fmtTime, won } from "@/lib/types";

const SIZE = 50;

function Tile({ label, value, sub }: { label: string; value: string; sub?: string }) {
  return (
    <div className="tile">
      <div className="muted small">{label}</div>
      <div className="tile-num">{value}</div>
      {sub && <div className="muted small">{sub}</div>}
    </div>
  );
}

export default function BillingPage() {
  const [s, setS] = useState<BillingSummary | null>(null);
  const [q, setQ] = useState("");
  const [query, setQuery] = useState("");
  const [status, setStatus] = useState("");
  const [store, setStore] = useState("google");
  const [page, setPage] = useState(1);
  const [data, setData] = useState<Page<Purchase> | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  const loadSummary = useCallback(() => {
    api<BillingSummary>("/admin/billing/summary").then(setS).catch((e) => setError((e as Error).message));
  }, []);
  const load = useCallback(() => {
    const p = new URLSearchParams({ page: String(page), size: String(SIZE) });
    if (query) p.set("q", query);
    if (status) p.set("status", status);
    if (store) p.set("store", store);
    api<Page<Purchase>>(`/admin/billing/purchases?${p}`).then(setData).catch((e) => setError((e as Error).message));
  }, [query, status, store, page]);
  useEffect(loadSummary, [loadSummary]);
  useEffect(load, [load]);

  async function refund(p: Purchase) {
    setError("");
    let quote: RefundQuote;
    try {
      quote = await api<RefundQuote>(`/admin/billing/purchases/${p.id}/refund-quote`);
    } catch (e) {
      setError((e as Error).message);
      return;
    }
    const used = quote.points - quote.left_points;
    const full = used === 0;
    const reason = prompt(
      `${p.email ?? "탈퇴 회원"}의 ${won(p.price_krw)} 결제(${p.points}P)를 환불 처리할까요?\n\n` +
        (full
          ? `아직 쓰지 않았어요. 전액 ${won(quote.refund_krw)}을 환불하고 ${quote.points}P를 회수합니다.\n`
          : `이미 ${used}P를 썼어요(무료 포인트부터, 먼저 충전한 것부터 쓴 것으로 계산).\n` +
            `환불 정책에 따라 ${won(p.price_krw)} × ${quote.left_points} / ${quote.points} = ${won(quote.refund_krw)}을 환불하고 ` +
            `남은 ${quote.left_points}P를 회수합니다.\n`) +
        "실제 돈은 구글 플레이 콘솔 > 주문 관리에서 이 금액만큼 돌려주세요.\n\n환불 까닭:",
      "고객 요청 환불",
    );
    if (!reason) return;
    try {
      await api(`/admin/billing/purchases/${p.id}/refund`, {
        method: "POST",
        json: { reason, refund_krw: quote.refund_krw, refund_points: quote.left_points },
      });
      setMsg(`환불 처리했어요. 구글 플레이 콘솔에서 ${won(quote.refund_krw)}을 돌려주세요.`);
      load();
      loadSummary();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  async function syncVoided() {
    setError("");
    setMsg("");
    try {
      const r = await api<{ refunded: number }>("/admin/billing/sync-voided", { method: "POST" });
      setMsg(r.refunded ? `구글에서 환불된 결제 ${r.refunded}건을 처리했어요.` : "새로 환불된 결제가 없어요.");
      load();
      loadSummary();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  const pages = Math.max(1, Math.ceil((data?.total ?? 0) / SIZE));
  const max = Math.max(1, ...(s?.daily.map((d) => d.amount) ?? [1]));

  return (
    <div>
      <div className="head">
        <h1>매출·결제</h1>
        <Link href="/billing/settings">결제 설정 →</Link>
      </div>
      {s && !s.store_ready && (
        <p className="warn small">
          구글 결제를 아직 받지 않아요: {s.store_problem} 그 전에는 운영자 계정만 앱에서 시험 충전을 할 수 있어요.
        </p>
      )}
      {s && <p className="muted small">{s.note} 날짜는 한국 시간, 시험 결제는 빼고 셉니다.</p>}
      {error && <p className="error">{error}</p>}
      {msg && <p className="ok">{msg}</p>}

      {s && (
        <>
          <div className="tiles">
            <Tile label="오늘 매출" value={won(s.today.amount)} sub={`${s.today.count}건 · 환불 ${won(s.today.refund_amount)}`} />
            <Tile label="이번 달 매출" value={won(s.month.amount)} sub={`${s.month.count}건 · 환불 ${won(s.month.refund_amount)}`} />
            <Tile label="이번 달 순매출" value={won(s.month.net)} />
            <Tile label="누적 순매출" value={won(s.all_time.net)} sub={`결제 ${won(s.all_time.gross)} · 환불 ${won(s.all_time.refunded)}`} />
          </div>
          <h3>최근 30일 매출</h3>
          <div className="bars card">
            {s.daily.map((d) => (
              <div key={d.date} className="bar" title={`${d.date} · ${won(d.amount)} (${d.count}건), 환불 ${won(d.refund_amount)}`}>
                <span className="bar-fill" style={{ height: `${(d.amount / max) * 100}%` }} />
                <span className="bar-d small muted">{d.date.slice(8)}</span>
              </div>
            ))}
          </div>
          <p className="small">
            최근 30일 포인트로 연 풀이:{" "}
            {Object.entries(s.unlocks)
              .map(([k, n]) => `${ITEM_LABEL[k] ?? k} ${n}`)
              .join(" · ")}
          </p>
        </>
      )}

      <div className="head" style={{ marginTop: 18 }}>
        <h2>결제 내역</h2>
        <button onClick={syncVoided} title="구글에서 환불·취소된 결제(최근 30일)를 가져와 포인트를 뺍니다">
          구글 환불 내역 가져오기
        </button>
      </div>
      <form
        className="filters"
        onSubmit={(e) => {
          e.preventDefault();
          setPage(1);
          setQuery(q.trim());
        }}
      >
        <input placeholder="이메일 또는 주문번호(GPA.…)" value={q} onChange={(e) => setQ(e.target.value)} />
        <select value={store} onChange={(e) => { setStore(e.target.value); setPage(1); }}>
          <option value="google">진짜 결제</option>
          <option value="test">시험 결제</option>
          <option value="">전체</option>
        </select>
        <select value={status} onChange={(e) => { setStatus(e.target.value); setPage(1); }}>
          <option value="">상태 전체</option>
          <option value="paid">결제됨</option>
          <option value="refunded">환불됨</option>
        </select>
        <button type="submit">검색</button>
      </form>

      <table className="table">
        <thead>
          <tr>
            <th>결제한 때</th>
            <th>회원</th>
            <th>상품</th>
            <th>금액</th>
            <th>주문번호</th>
            <th>상태</th>
            <th />
          </tr>
        </thead>
        <tbody>
          {data?.items.map((p) => (
            <tr key={p.id}>
              <td className="small muted nowrap">{fmtTime(p.created_at)}</td>
              <td>{p.email ?? <span className="muted">탈퇴 회원</span>}</td>
              <td className="nowrap">
                {p.points}P {p.store === "test" && <span className="badge">시험</span>}
              </td>
              <td className="nowrap">{won(p.price_krw)}</td>
              <td className="mono small">{p.order_id ?? "-"}</td>
              <td className="nowrap">
                {p.status === "paid" ? (
                  "결제됨"
                ) : (
                  <span className="warn" title={p.refund_reason ?? ""}>
                    환불됨{p.refund_krw != null && p.refund_krw !== p.price_krw && ` ${won(p.refund_krw)}`}{" "}
                    {p.refunded_at && <span className="small muted">{fmtTime(p.refunded_at)}</span>}
                  </span>
                )}
              </td>
              <td>
                {p.status === "paid" && (
                  <button className="link" onClick={() => refund(p)}>
                    환불 처리
                  </button>
                )}
              </td>
            </tr>
          ))}
          {data && data.items.length === 0 && (
            <tr>
              <td colSpan={7} className="muted center-text">
                결제 내역이 없어요.
              </td>
            </tr>
          )}
        </tbody>
      </table>
      <div className="pager">
        <button disabled={page <= 1} onClick={() => setPage(page - 1)}>
          이전
        </button>
        <span className="small muted">
          {page} / {pages}
        </span>
        <button disabled={page >= pages} onClick={() => setPage(page + 1)}>
          다음
        </button>
      </div>
    </div>
  );
}
