"use client";

import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/api";
import { AdminWallet, CONSENT_LABEL, Page, RELATION_LABEL, UserBrief, UserDetail, fmtTime, won } from "@/lib/types";

const SIZE = 50;

export default function UsersPage() {
  const [q, setQ] = useState("");
  const [query, setQuery] = useState("");
  const [status, setStatus] = useState("");
  const [page, setPage] = useState(1);
  const [data, setData] = useState<Page<UserBrief> | null>(null);
  const [sel, setSel] = useState<UserDetail | null>(null);
  const [wallet, setWallet] = useState<AdminWallet | null>(null);
  const [grant, setGrant] = useState({ amount: "", memo: "" });
  const [error, setError] = useState("");

  const load = useCallback(() => {
    const p = new URLSearchParams({ page: String(page), size: String(SIZE) });
    if (query) p.set("q", query);
    if (status) p.set("status", status);
    api<Page<UserBrief>>(`/admin/users?${p}`).then(setData).catch((e) => setError((e as Error).message));
  }, [query, status, page]);
  useEffect(load, [load]);

  function open(id: string) {
    setError("");
    setWallet(null);
    api<UserDetail>(`/admin/users/${id}`).then(setSel).catch((e) => setError((e as Error).message));
    api<AdminWallet>(`/admin/users/${id}/points`).then(setWallet).catch(() => setWallet(null));
  }

  async function give() {
    if (!sel) return;
    const amount = Math.trunc(Number(grant.amount));
    if (!amount || !grant.memo.trim()) {
      setError("포인트(빼려면 마이너스)와 까닭을 적어 주세요.");
      return;
    }
    setError("");
    try {
      setWallet(
        await api<AdminWallet>(`/admin/users/${sel.id}/points`, {
          method: "POST",
          json: { amount, memo: grant.memo.trim() },
        }),
      );
      setGrant({ amount: "", memo: "" });
    } catch (e) {
      setError((e as Error).message);
    }
  }

  const pages = Math.max(1, Math.ceil((data?.total ?? 0) / SIZE));

  return (
    <div>
      <div className="head">
        <h1>회원</h1>
        <span className="muted small">{data ? `${data.total.toLocaleString("ko-KR")}명` : ""}</span>
      </div>
      <p className="muted small">
        생년월일·태어난 시각은 운영자 화면에도 보이지 않아요. 회원 상세를 열 때마다 작업 기록에 남습니다.
      </p>
      <form
        className="filters"
        onSubmit={(e) => {
          e.preventDefault();
          setPage(1);
          setQuery(q.trim());
        }}
      >
        <input placeholder="이메일 검색" value={q} onChange={(e) => setQ(e.target.value)} />
        <select
          value={status}
          onChange={(e) => {
            setStatus(e.target.value);
            setPage(1);
          }}
        >
          <option value="">전체</option>
          <option value="active">이용 중</option>
          <option value="withdrawn">탈퇴</option>
        </select>
        <button type="submit">검색</button>
      </form>
      {error && <p className="error">{error}</p>}

      <div className="split">
        <table className="table">
          <thead>
            <tr>
              <th>가입한 때</th>
              <th>이메일</th>
              <th>상태</th>
              <th>프로필</th>
            </tr>
          </thead>
          <tbody>
            {data?.items.map((u) => (
              <tr key={u.id} className={sel?.id === u.id ? "sel" : ""} onClick={() => open(u.id)}>
                <td className="small muted nowrap">{fmtTime(u.created_at)}</td>
                <td>
                  {u.email}
                  {u.role === "admin" && <span className="badge pin" style={{ marginLeft: 6 }}>운영자</span>}
                </td>
                <td className="nowrap">{u.status === "active" ? "이용 중" : <span className="muted">탈퇴</span>}</td>
                <td>{u.profile_count}</td>
              </tr>
            ))}
            {data && data.items.length === 0 && (
              <tr>
                <td colSpan={4} className="muted center-text">
                  찾는 회원이 없어요.
                </td>
              </tr>
            )}
          </tbody>
        </table>

        {sel && (
          <aside className="panel">
            <div className="head">
              <h2>{sel.email}</h2>
              <button className="link" onClick={() => setSel(null)}>
                닫기
              </button>
            </div>
            <p className="small muted">
              가입 {fmtTime(sel.created_at)}
              {sel.withdrawn_at && ` · 탈퇴 ${fmtTime(sel.withdrawn_at)}`}
              {sel.role === "admin" && " · 운영자"}
            </p>
            <p className="small">
              궁합 {sel.counts.compat} · 보관함 {sel.counts.saved} · 문의 {sel.counts.inquiries}
              {sel.counts.inquiries_open > 0 && <span className="warn"> (답변 대기 {sel.counts.inquiries_open})</span>}
            </p>

            <h3>포인트</h3>
            {!wallet ? (
              <p className="muted small">불러오는 중…</p>
            ) : (
              <>
                <p className="small">
                  잔액 <b>{wallet.balance}P</b> <span className="muted">(충전 {wallet.paid}P · 받은 {wallet.bonus}P)</span>
                  {wallet.purchases.length > 0 &&
                    ` · 결제 ${wallet.purchases.filter((p) => p.store === "google").length}건 ${won(
                      wallet.purchases.filter((p) => p.store === "google" && p.status === "paid").reduce((a, p) => a + p.price_krw, 0),
                    )}`}
                </p>
                <div className="filters" style={{ margin: "6px 0" }}>
                  <input
                    style={{ width: 90 }}
                    type="number"
                    placeholder="포인트"
                    value={grant.amount}
                    onChange={(e) => setGrant({ ...grant, amount: e.target.value })}
                  />
                  <input
                    style={{ width: 180 }}
                    placeholder="까닭(예: 오류 사과)"
                    value={grant.memo}
                    onChange={(e) => setGrant({ ...grant, memo: e.target.value })}
                  />
                  <button onClick={give}>지급</button>
                </div>
                {wallet.unlocks.length > 0 && (
                  <p className="small muted">연 풀이: {wallet.unlocks.map((u) => u.label).join(", ")}</p>
                )}
                <ul className="versions">
                  {wallet.history.slice(0, 10).map((h, i) => (
                    <li key={i} className="small">
                      {h.points > 0 ? "+" : ""}
                      {h.points}P {h.memo} <span className="muted">· {fmtTime(h.created_at)}</span>
                    </li>
                  ))}
                </ul>
              </>
            )}

            <h3>출생 프로필 {sel.profiles.length}개</h3>
            {sel.profiles.length === 0 ? (
              <p className="muted small">없음</p>
            ) : (
              <ul className="versions">
                {sel.profiles.map((p) => (
                  <li key={p.id}>
                    {p.nickname} <span className="muted small">· {RELATION_LABEL[p.relation] ?? p.relation}</span>
                    {p.hour_unknown && <span className="muted small"> · 시간 모름</span>}
                  </li>
                ))}
              </ul>
            )}

            <h3>동의</h3>
            {sel.consents.length === 0 ? (
              <p className="muted small">없음</p>
            ) : (
              <ul className="versions">
                {sel.consents.map((c, i) => (
                  <li key={i} className="small">
                    {CONSENT_LABEL[c.kind] ?? c.kind} <span className="muted">({c.version}) · {fmtTime(c.agreed_at)}</span>
                  </li>
                ))}
              </ul>
            )}
          </aside>
        )}
      </div>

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
