"use client";

import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/api";
import { Notice, fmtTime } from "@/lib/types";

type Draft = { title: string; body: string; pinned: boolean; published: boolean };
const EMPTY: Draft = { title: "", body: "", pinned: false, published: true };

export default function NoticesPage() {
  const [items, setItems] = useState<Notice[] | null>(null);
  const [editing, setEditing] = useState<Notice | "new" | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  const load = useCallback(() => {
    api<Notice[]>("/admin/notices").then(setItems).catch((e) => setError((e as Error).message));
  }, []);
  useEffect(load, [load]);

  function done(m: string) {
    setEditing(null);
    setMsg(m);
    setTimeout(() => setMsg(""), 3000);
    load();
  }

  async function quick(n: Notice, json: Partial<Draft>, m: string) {
    try {
      await api(`/admin/notices/${n.id}`, { method: "PUT", json });
      done(m);
    } catch (e) {
      setError((e as Error).message);
    }
  }

  async function remove(n: Notice) {
    if (!confirm(`'${n.title}' 공지를 지울까요? 되돌릴 수 없어요. 잠시 내리려면 '숨기기'를 쓰세요.`)) return;
    try {
      await api(`/admin/notices/${n.id}`, { method: "DELETE" });
      done("지웠어요.");
    } catch (e) {
      setError((e as Error).message);
    }
  }

  return (
    <div>
      <div className="head">
        <h1>공지</h1>
        <button className="primary" onClick={() => setEditing("new")}>새 공지</button>
      </div>
      <p className="muted small">공개 중인 공지는 앱의 공지 목록에 바로 보입니다. 고정한 공지가 맨 위에 와요.</p>
      {msg && <p className="ok">{msg}</p>}
      {error && <p className="error">{error}</p>}

      <div className="split">
        <table className="table">
          <thead>
            <tr>
              <th>제목</th>
              <th>상태</th>
              <th>작성</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {items?.map((n) => (
              <tr key={n.id} className={editing !== "new" && editing?.id === n.id ? "sel" : ""} onClick={() => setEditing(n)}>
                <td>
                  {n.pinned && <span className="badge pin">고정</span>} {n.title}
                </td>
                <td>{n.published ? <span className="badge published">공개</span> : <span className="badge draft">숨김</span>}</td>
                <td className="small muted">{fmtTime(n.created_at)}</td>
                <td className="nowrap" onClick={(e) => e.stopPropagation()}>
                  <button className="link" onClick={() => quick(n, { published: !n.published }, n.published ? "숨겼어요." : "공개했어요.")}>
                    {n.published ? "숨기기" : "공개"}
                  </button>
                  <button className="link" onClick={() => quick(n, { pinned: !n.pinned }, n.pinned ? "고정을 풀었어요." : "맨 위에 고정했어요.")}>
                    {n.pinned ? "고정 풀기" : "고정"}
                  </button>
                  <button className="link danger" onClick={() => remove(n)}>지우기</button>
                </td>
              </tr>
            ))}
            {items && !items.length && (
              <tr>
                <td colSpan={4} className="muted center-text">공지가 없어요.</td>
              </tr>
            )}
          </tbody>
        </table>
        {editing && (
          <aside className="panel">
            <NoticeForm key={editing === "new" ? "new" : editing.id} notice={editing === "new" ? null : editing} onDone={done} onClose={() => setEditing(null)} />
          </aside>
        )}
      </div>
    </div>
  );
}

function NoticeForm({ notice, onDone, onClose }: { notice: Notice | null; onDone: (m: string) => void; onClose: () => void }) {
  const [d, setD] = useState<Draft>(notice ? { title: notice.title, body: notice.body, pinned: notice.pinned, published: notice.published } : EMPTY);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    const json = { ...d, title: d.title.trim(), body: d.body.trim() };
    try {
      if (notice) await api(`/admin/notices/${notice.id}`, { method: "PUT", json });
      else await api("/admin/notices", { method: "POST", json });
      onDone(notice ? "저장했어요." : json.published ? "공지를 올렸어요." : "숨긴 상태로 저장했어요.");
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={submit}>
      <div className="head">
        <h2>{notice ? "공지 고치기" : "새 공지"}</h2>
        <button type="button" className="link" onClick={onClose}>닫기</button>
      </div>
      <label>제목<input value={d.title} maxLength={200} onChange={(e) => setD({ ...d, title: e.target.value })} required /></label>
      <label>내용<textarea rows={10} value={d.body} onChange={(e) => setD({ ...d, body: e.target.value })} required /></label>
      <label className="check"><input type="checkbox" checked={d.pinned} onChange={(e) => setD({ ...d, pinned: e.target.checked })} /> 맨 위에 고정</label>
      <label className="check"><input type="checkbox" checked={d.published} onChange={(e) => setD({ ...d, published: e.target.checked })} /> 앱에 공개</label>
      {error && <p className="error">{error}</p>}
      <button className="primary" disabled={busy || !d.title.trim() || !d.body.trim()}>{notice ? "저장" : "올리기"}</button>
    </form>
  );
}
