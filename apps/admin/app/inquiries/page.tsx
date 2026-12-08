"use client";

import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/api";
import { Inquiry, Page, fmtTime } from "@/lib/types";

type Tab = "open" | "answered" | "";
const TABS: [Tab, string][] = [["open", "답변 대기"], ["answered", "답변 완료"], ["", "전체"]];
const SIZE = 50;

export default function InquiriesPage() {
  const [tab, setTab] = useState<Tab>("open");
  const [page, setPage] = useState(1);
  const [data, setData] = useState<Page<Inquiry> | null>(null);
  const [sel, setSel] = useState<Inquiry | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  const load = useCallback(() => {
    const q = new URLSearchParams({ page: String(page), size: String(SIZE) });
    if (tab) q.set("status", tab);
    api<Page<Inquiry>>(`/admin/inquiries?${q}`).then(setData).catch((e) => setError((e as Error).message));
  }, [tab, page]);
  useEffect(load, [load]);

  const pages = Math.max(1, Math.ceil((data?.total ?? 0) / SIZE));

  function done(m: string) {
    setSel(null);
    setMsg(m);
    setTimeout(() => setMsg(""), 3000);
    load();
  }

  return (
    <div>
      <div className="head">
        <h1>1:1 문의</h1>
      </div>
      <p className="muted small">답변을 저장하면 사용자 앱의 마이 &gt; 고객센터 &gt; 내 문의에 바로 보입니다. 답변 대기는 오래된 문의부터 보여요.</p>
      <div className="tabs">
        {TABS.map(([t, label]) => (
          <button
            key={label}
            type="button"
            className={tab === t ? "on" : ""}
            onClick={() => {
              setTab(t);
              setPage(1);
              setSel(null);
            }}
          >
            {label}
          </button>
        ))}
      </div>
      {msg && <p className="ok">{msg}</p>}
      {error && <p className="error">{error}</p>}

      <div className="split">
        <table className="table">
          <thead>
            <tr>
              <th>받은 때</th>
              <th>분류</th>
              <th>제목</th>
              <th>보낸 사람</th>
              <th>상태</th>
            </tr>
          </thead>
          <tbody>
            {data?.items.map((i) => (
              <tr key={i.id} className={sel?.id === i.id ? "sel" : ""} onClick={() => setSel(i)}>
                <td className="small muted nowrap">{fmtTime(i.created_at)}</td>
                <td className="nowrap">{i.category}</td>
                <td>{i.title}</td>
                <td className="small">
                  {i.user_email ?? "(지워진 계정)"}
                  {i.user_status === "withdrawn" && <span className="muted"> · 탈퇴</span>}
                </td>
                <td>{i.status === "open" ? <span className="badge reviewed">대기</span> : <span className="badge published">완료</span>}</td>
              </tr>
            ))}
            {data && !data.items.length && (
              <tr>
                <td colSpan={5} className="muted center-text">문의가 없어요.</td>
              </tr>
            )}
          </tbody>
        </table>
        {sel && (
          <aside className="panel">
            <AnswerForm key={sel.id} inquiry={sel} onDone={done} onClose={() => setSel(null)} />
          </aside>
        )}
      </div>
      <div className="pager">
        <button disabled={page <= 1} onClick={() => setPage(page - 1)}>이전</button>
        <span>
          {page} / {pages} 쪽 · 모두 {data?.total ?? 0}건
        </span>
        <button disabled={page >= pages} onClick={() => setPage(page + 1)}>다음</button>
      </div>
    </div>
  );
}

function AnswerForm({ inquiry, onDone, onClose }: { inquiry: Inquiry; onDone: (m: string) => void; onClose: () => void }) {
  const [answer, setAnswer] = useState(inquiry.answer ?? "");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      await api(`/admin/inquiries/${inquiry.id}/answer`, { method: "PUT", json: { answer: answer.trim() } });
      onDone(inquiry.answer ? "답변을 고쳤어요." : "답변을 보냈어요.");
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={submit}>
      <div className="head">
        <h2>{inquiry.title}</h2>
        <button type="button" className="link" onClick={onClose}>닫기</button>
      </div>
      <p className="muted small">
        {inquiry.category} · {fmtTime(inquiry.created_at)} · {inquiry.user_email ?? "(지워진 계정)"}
      </p>
      <div className="card pre">{inquiry.body}</div>
      {inquiry.answered_at && <p className="muted small">답변한 때 {fmtTime(inquiry.answered_at)}</p>}
      <label>답변<textarea rows={8} value={answer} maxLength={5000} onChange={(e) => setAnswer(e.target.value)} required /></label>
      {error && <p className="error">{error}</p>}
      <button className="primary" disabled={busy || !answer.trim()}>{inquiry.answer ? "답변 고치기" : "답변 보내기"}</button>
    </form>
  );
}
