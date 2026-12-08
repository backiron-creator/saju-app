"use client";

import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/api";
import { FAQ_CATEGORIES, Faq, fmtTime } from "@/lib/types";

type Draft = { category: string; question: string; answer: string; sort_order: number; published: boolean };
const EMPTY: Draft = { category: FAQ_CATEGORIES[0], question: "", answer: "", sort_order: 100, published: true };

export default function FaqsPage() {
  const [items, setItems] = useState<Faq[] | null>(null);
  const [editing, setEditing] = useState<Faq | "new" | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  const load = useCallback(() => {
    api<Faq[]>("/admin/faqs").then(setItems).catch((e) => setError((e as Error).message));
  }, []);
  useEffect(load, [load]);

  function done(m: string) {
    setEditing(null);
    setMsg(m);
    setTimeout(() => setMsg(""), 3000);
    load();
  }

  async function togglePublished(f: Faq) {
    try {
      await api(`/admin/faqs/${f.id}`, { method: "PUT", json: { published: !f.published } });
      done(f.published ? "숨겼어요." : "공개했어요.");
    } catch (e) {
      setError((e as Error).message);
    }
  }

  async function remove(f: Faq) {
    if (!confirm(`'${f.question}'을(를) 지울까요? 되돌릴 수 없어요. 잠시 내리려면 '숨기기'를 쓰세요.`)) return;
    try {
      await api(`/admin/faqs/${f.id}`, { method: "DELETE" });
      done("지웠어요.");
    } catch (e) {
      setError((e as Error).message);
    }
  }

  return (
    <div>
      <div className="head">
        <h1>자주 묻는 질문</h1>
        <button className="primary" onClick={() => setEditing("new")}>새 질문</button>
      </div>
      <p className="muted small">공개 중인 질문은 앱의 고객센터에 바로 보입니다. 순서 번호가 작을수록 위에 나와요.</p>
      {msg && <p className="ok">{msg}</p>}
      {error && <p className="error">{error}</p>}

      <div className="split">
        <table className="table">
          <thead>
            <tr>
              <th>순서</th>
              <th>분류</th>
              <th>질문</th>
              <th>상태</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {items?.map((f) => (
              <tr key={f.id} className={editing !== "new" && editing?.id === f.id ? "sel" : ""} onClick={() => setEditing(f)}>
                <td className="small muted">{f.sort_order}</td>
                <td className="nowrap">{f.category}</td>
                <td>{f.question}</td>
                <td>{f.published ? <span className="badge published">공개</span> : <span className="badge draft">숨김</span>}</td>
                <td className="nowrap" onClick={(e) => e.stopPropagation()}>
                  <button className="link" onClick={() => togglePublished(f)}>{f.published ? "숨기기" : "공개"}</button>
                  <button className="link danger" onClick={() => remove(f)}>지우기</button>
                </td>
              </tr>
            ))}
            {items && !items.length && (
              <tr>
                <td colSpan={5} className="muted center-text">질문이 없어요.</td>
              </tr>
            )}
          </tbody>
        </table>
        {editing && (
          <aside className="panel">
            <FaqForm key={editing === "new" ? "new" : editing.id} faq={editing === "new" ? null : editing} onDone={done} onClose={() => setEditing(null)} />
          </aside>
        )}
      </div>
    </div>
  );
}

function FaqForm({ faq, onDone, onClose }: { faq: Faq | null; onDone: (m: string) => void; onClose: () => void }) {
  const [d, setD] = useState<Draft>(
    faq ? { category: faq.category, question: faq.question, answer: faq.answer, sort_order: faq.sort_order, published: faq.published } : EMPTY,
  );
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    const json = { ...d, question: d.question.trim(), answer: d.answer.trim() };
    try {
      if (faq) await api(`/admin/faqs/${faq.id}`, { method: "PUT", json });
      else await api("/admin/faqs", { method: "POST", json });
      onDone(faq ? "저장했어요." : "질문을 올렸어요.");
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={submit}>
      <div className="head">
        <h2>{faq ? "질문 고치기" : "새 질문"}</h2>
        <button type="button" className="link" onClick={onClose}>닫기</button>
      </div>
      {faq && <p className="muted small">마지막 수정 {fmtTime(faq.updated_at)}</p>}
      <label>
        분류
        <select value={d.category} onChange={(e) => setD({ ...d, category: e.target.value })}>
          {FAQ_CATEGORIES.map((c) => (
            <option key={c}>{c}</option>
          ))}
        </select>
      </label>
      <label>질문<input value={d.question} maxLength={300} onChange={(e) => setD({ ...d, question: e.target.value })} required /></label>
      <label>답변<textarea rows={8} value={d.answer} maxLength={5000} onChange={(e) => setD({ ...d, answer: e.target.value })} required /></label>
      <label>순서 번호<input type="number" value={d.sort_order} onChange={(e) => setD({ ...d, sort_order: Number(e.target.value) || 0 })} /></label>
      <label className="check"><input type="checkbox" checked={d.published} onChange={(e) => setD({ ...d, published: e.target.checked })} /> 앱에 공개</label>
      {error && <p className="error">{error}</p>}
      <button className="primary" disabled={busy || !d.question.trim() || !d.answer.trim()}>{faq ? "저장" : "올리기"}</button>
    </form>
  );
}
