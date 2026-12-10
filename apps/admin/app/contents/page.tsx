"use client";

import Link from "next/link";
import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/api";
import { Content, ContentStatus, FortuneRules, Page, PERIOD_LABEL, STATUS_LABEL, fmtTime } from "@/lib/types";

const SIZE = 50;

export default function ContentsPage() {
  const [filter, setFilter] = useState({ category: "fortune", status: "", q: "" });
  const [qInput, setQInput] = useState("");
  const [page, setPage] = useState(1);
  const [data, setData] = useState<Page<Content> | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");
  const [selected, setSelected] = useState<Set<number>>(new Set());
  const [editing, setEditing] = useState<Content | null>(null);
  const [creating, setCreating] = useState(false);
  const [rules, setRules] = useState<FortuneRules | null>(null);
  const [ready, setReady] = useState(false);

  // 현황표에서 넘어오면 ?q=키 가 붙어 있다
  useEffect(() => {
    const p = new URLSearchParams(location.search);
    const q = p.get("q") ?? "";
    setQInput(q);
    setFilter((f) => ({ ...f, q, status: p.get("status") ?? f.status }));
    api<FortuneRules>("/admin/fortune-rules").then(setRules).catch(() => {});
    const id = p.get("id"); // 작업 기록에서 넘어온 문장 하나
    if (id) api<Content>(`/admin/contents/${id}`).then(setEditing).catch((e) => setError((e as Error).message));
    setReady(true);
  }, []);

  const load = useCallback(async () => {
    const p = new URLSearchParams({ page: String(page), size: String(SIZE) });
    if (filter.category) p.set("category", filter.category);
    if (filter.status) p.set("status", filter.status);
    if (filter.q) p.set("q", filter.q);
    try {
      setData(await api<Page<Content>>(`/admin/contents?${p}`));
      setError("");
    } catch (e) {
      setError((e as Error).message);
    }
  }, [filter, page]);

  useEffect(() => {
    if (ready) load();
  }, [load, ready]);

  function flash(m: string) {
    setMsg(m);
    setTimeout(() => setMsg(""), 3000);
  }

  // 단계를 건너뛰지 않도록: 검수 완료는 초안에만, 게시는 검수 완료에만 적용한다
  const FROM: Record<ContentStatus, ContentStatus[]> = {
    reviewed: ["draft"],
    published: ["reviewed"],
    draft: ["reviewed", "published"],
  };

  async function bulk(status: ContentStatus) {
    const picked = (data?.items ?? []).filter((c) => selected.has(c.id));
    const targets = picked.filter((c) => FROM[status].includes(c.status));
    const skipped = picked.length - targets.length;
    if (!targets.length) {
      flash(`'${STATUS_LABEL[status]}'(으)로 바꿀 수 있는 문장이 없어요.`);
      return;
    }
    const live = targets.filter((c) => c.status === "published").length;
    if (live && !confirm(`게시 중인 문장 ${live}건이 앱에서 빠집니다. 계속할까요?`)) return;
    let ok = 0;
    const fails: string[] = [];
    for (const c of targets) {
      try {
        await api(`/admin/contents/${c.id}`, { method: "PUT", json: { status } });
        ok++;
      } catch (e) {
        fails.push(`${c.key} v${c.version}: ${(e as Error).message}`);
      }
    }
    setSelected(new Set());
    flash(
      `${ok}건을 '${STATUS_LABEL[status]}'(으)로 바꿨어요.` +
        (skipped ? ` 단계가 맞지 않는 ${skipped}건은 건너뛰었어요.` : "") +
        (fails.length ? ` 실패 ${fails.length}건` : ""),
    );
    setError(fails.join("\n"));
    load();
  }

  // 검색 결과(분류 + 검색어)의 초안·검수 완료 문장을 한꺼번에 게시
  async function publishAll() {
    if (!filter.category) return;
    const what = filter.q ? `'${filter.q}' 검색 결과` : "이 분류 전체";
    if (!confirm(`${what}의 초안·검수 완료 문장을 모두 게시할까요? 게시하면 바로 앱에 나와요.`)) return;
    try {
      const r = await api<{ published: number }>("/admin/contents/publish-all", {
        method: "POST",
        json: { category: filter.category, q: filter.q },
      });
      flash(r.published ? `${r.published}건을 게시했어요. 이제 앱에 나와요.` : "게시할 초안이 없어요.");
      load();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  const items = data?.items ?? [];
  const allChecked = items.length > 0 && items.every((c) => selected.has(c.id));
  const pages = data ? Math.max(1, Math.ceil(data.total / SIZE)) : 1;

  return (
    <div>
      <div className="head">
        <h1>운세 문장</h1>
        <button className="primary" onClick={() => { setCreating(true); setEditing(null); }}>
          새 문장
        </button>
      </div>
      <p className="muted small">
        초안 → 검수 완료 → 게시 순서로 올립니다. 한 장씩 넘기며 읽고 게시하려면 <Link href="/contents/review">문장 검수</Link> 화면을 쓰세요. 앱에는 <b>게시 중</b>인 문장만 나가요. 한꺼번에 올리려면 검색한 뒤
        <b>검색 결과 모두 게시</b>를 누르세요(검수 단계를 건너뜀). 게시 중인 문장을 고치면 새 버전(초안)이
        생기고, 새 버전을 게시할 때까지 기존 문장이 계속 나갑니다.
      </p>

      <form
        className="filters"
        onSubmit={(e) => {
          e.preventDefault();
          setPage(1);
          setFilter((f) => ({ ...f, q: qInput.trim() }));
        }}
      >
        <select value={filter.category} onChange={(e) => { setPage(1); setFilter({ ...filter, category: e.target.value }); }}>
          <option value="fortune">운세(fortune)</option>
          <option value="dream">꿈해몽(dream)</option>
          <option value="">모든 분류</option>
        </select>
        <select value={filter.status} onChange={(e) => { setPage(1); setFilter({ ...filter, status: e.target.value }); }}>
          <option value="">모든 상태</option>
          <option value="draft">초안</option>
          <option value="reviewed">검수 완료</option>
          <option value="published">게시 중</option>
        </select>
        <input placeholder="키나 문장 검색 (예: 식신:재물)" value={qInput} onChange={(e) => setQInput(e.target.value)} />
        <button>검색</button>
        {filter.category && (
          <button type="button" className="primary" onClick={publishAll} title="검수 단계를 건너뛰고 바로 게시합니다">
            {filter.q ? "검색 결과 모두 게시" : "이 분류 모두 게시"}
          </button>
        )}
      </form>

      {msg && <p className="ok">{msg}</p>}
      {error && <p className="error pre">{error}</p>}

      {selected.size > 0 && (
        <div className="bulk">
          {selected.size}건 선택
          <button onClick={() => bulk("reviewed")}>초안 → 검수 완료</button>
          <button onClick={() => bulk("published")}>검수 완료 → 게시</button>
          <button onClick={() => bulk("draft")}>초안으로 되돌리기</button>
          <button className="link" onClick={() => setSelected(new Set())}>선택 해제</button>
        </div>
      )}

      <div className="split">
        <table className="table">
          <thead>
            <tr>
              <th>
                <input
                  type="checkbox"
                  aria-label="모두 선택"
                  checked={allChecked}
                  onChange={() => setSelected(allChecked ? new Set() : new Set(items.map((c) => c.id)))}
                />
              </th>
              <th>키</th>
              <th>문장</th>
              <th>상태</th>
              <th>버전</th>
              <th>수정</th>
            </tr>
          </thead>
          <tbody>
            {items.map((c) => (
              <tr key={c.id} className={editing?.id === c.id ? "sel" : ""} onClick={() => { setEditing(c); setCreating(false); }}>
                <td onClick={(e) => e.stopPropagation()}>
                  <input
                    type="checkbox"
                    checked={selected.has(c.id)}
                    onChange={() => {
                      const s = new Set(selected);
                      if (s.has(c.id)) s.delete(c.id);
                      else s.add(c.id);
                      setSelected(s);
                    }}
                  />
                </td>
                <td className="mono nowrap">{c.key}</td>
                <td className="clip">{c.body}</td>
                <td><span className={`badge ${c.status}`}>{STATUS_LABEL[c.status]}</span></td>
                <td>v{c.version}</td>
                <td className="small muted">{fmtTime(c.updated_at)}</td>
              </tr>
            ))}
            {data && !items.length && (
              <tr>
                <td colSpan={6} className="muted center-text">문장이 없어요.</td>
              </tr>
            )}
          </tbody>
        </table>

        {(editing || creating) && (
          <aside className="panel">
            {creating ? (
              <NewContent rules={rules} onDone={(c) => { setCreating(false); setEditing(c); flash("초안으로 저장했어요."); load(); }} onClose={() => setCreating(false)} />
            ) : (
              editing && <EditContent key={editing.id} content={editing} onSaved={(c, m) => { setEditing(c); flash(m); load(); }} onClose={() => setEditing(null)} />
            )}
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

function EditContent({ content, onSaved, onClose }: { content: Content; onSaved: (c: Content, msg: string) => void; onClose: () => void }) {
  const [body, setBody] = useState(content.body);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [versions, setVersions] = useState<Content[]>([]);
  const changed = body.trim() !== content.body;

  useEffect(() => {
    const p = new URLSearchParams({ category: content.category, q: content.key, size: "200" });
    api<Page<Content>>(`/admin/contents?${p}`)
      .then((r) => setVersions(r.items.filter((c) => c.key === content.key)))
      .catch(() => {});
  }, [content]);

  async function put(json: { body?: string; status?: ContentStatus }, msg: string) {
    setBusy(true);
    setError("");
    try {
      onSaved(await api<Content>(`/admin/contents/${content.id}`, { method: "PUT", json }), msg);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div>
      <div className="head">
        <h2 className="mono">{content.key}</h2>
        <button className="link" onClick={onClose}>닫기</button>
      </div>
      <p className="small">
        <span className={`badge ${content.status}`}>{STATUS_LABEL[content.status]}</span> v{content.version} · {fmtTime(content.updated_at)}
      </p>
      <textarea rows={8} value={body} onChange={(e) => setBody(e.target.value)} />
      <div className="small muted">{body.length}자</div>
      {content.status === "published" && changed && (
        <p className="warn small">게시 중인 문장이에요. 저장하면 v{Math.max(...versions.map((v) => v.version), content.version) + 1} 초안이 새로 생기고, 지금 문장은 그대로 나갑니다.</p>
      )}
      {error && <p className="error">{error}</p>}
      <div className="actions">
        <button disabled={busy || !changed || !body.trim()} onClick={() => put({ body: body.trim() }, "저장했어요.")}>
          저장
        </button>
        {content.status === "draft" && (
          <button className="primary" disabled={busy || changed} onClick={() => put({ status: "reviewed" }, "검수 완료로 바꿨어요.")}>
            검수 완료
          </button>
        )}
        {content.status === "reviewed" && (
          <button className="primary" disabled={busy || changed} onClick={() => put({ status: "published" }, "게시했어요. 앱에 나갑니다.")}>
            게시
          </button>
        )}
        {content.status !== "draft" && (
          <button
            disabled={busy || changed}
            onClick={() => {
              if (content.status === "published" && !confirm("이 문장이 앱에서 빠집니다. 초안으로 되돌릴까요?")) return;
              put({ status: "draft" }, "초안으로 되돌렸어요.");
            }}
          >
            초안으로
          </button>
        )}
      </div>
      {changed && content.status !== "published" && <p className="muted small">상태를 바꾸려면 먼저 저장하세요.</p>}

      {versions.length > 1 && (
        <>
          <h3>이 키의 버전</h3>
          <ul className="versions">
            {versions.map((v) => (
              <li key={v.id} className={v.id === content.id ? "sel" : ""}>
                v{v.version} <span className={`badge ${v.status}`}>{STATUS_LABEL[v.status]}</span>
                <div className="small">{v.body}</div>
              </li>
            ))}
          </ul>
          <p className="muted small">앱에는 게시 중인 버전 가운데 가장 높은 버전이 나가요.</p>
        </>
      )}
    </div>
  );
}

function NewContent({ rules, onDone, onClose }: { rules: FortuneRules | null; onDone: (c: Content) => void; onClose: () => void }) {
  const [mode, setMode] = useState<"fortune" | "free">("fortune");
  const [period, setPeriod] = useState("daily");
  const [tenGod, setTenGod] = useState("");
  const [field, setField] = useState("");
  const [grade, setGrade] = useState("");
  const [variant, setVariant] = useState("1");
  const [category, setCategory] = useState("");
  const [freeKey, setFreeKey] = useState("");
  const [body, setBody] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!rules) return;
    setTenGod((v) => v || rules.ten_gods[0]);
    setField((v) => v || rules.fields[0]);
    setGrade((v) => v || rules.grades[0]);
  }, [rules]);

  const fortuneKey = [period, period === "weekly" ? null : tenGod, field, grade, variant || null].filter(Boolean).join(":");
  const key = mode === "fortune" ? fortuneKey : freeKey.trim();
  const cat = mode === "fortune" ? rules?.category ?? "fortune" : category.trim();

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      onDone(await api<Content>("/admin/contents", { method: "POST", json: { category: cat, key, body: body.trim() } }));
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={submit}>
      <div className="head">
        <h2>새 문장</h2>
        <button type="button" className="link" onClick={onClose}>닫기</button>
      </div>
      <div className="tabs">
        <button type="button" className={mode === "fortune" ? "on" : ""} onClick={() => setMode("fortune")}>운세 문장</button>
        <button type="button" className={mode === "free" ? "on" : ""} onClick={() => setMode("free")}>기타(일간·십성 설명 등)</button>
      </div>
      {mode === "fortune" ? (
        <div className="grid2">
          <label>기간
            <select value={period} onChange={(e) => setPeriod(e.target.value)}>
              {Object.entries(PERIOD_LABEL).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </label>
          {period !== "weekly" && (
            <label>십성
              <select value={tenGod} onChange={(e) => setTenGod(e.target.value)}>
                {rules?.ten_gods.map((t) => <option key={t}>{t}</option>)}
              </select>
            </label>
          )}
          <label>분야
            <select value={field} onChange={(e) => setField(e.target.value)}>
              {rules?.fields.map((t) => <option key={t}>{t}</option>)}
            </select>
          </label>
          <label>등급
            <select value={grade} onChange={(e) => setGrade(e.target.value)}>
              {rules?.grades.map((t) => <option key={t}>{t}</option>)}
            </select>
          </label>
          <label>변형 번호
            <input type="number" min={1} max={20} value={variant} onChange={(e) => setVariant(e.target.value)} />
          </label>
        </div>
      ) : (
        <div className="grid2">
          <label>분류<input value={category} onChange={(e) => setCategory(e.target.value)} placeholder="예: day_master" required /></label>
          <label>키<input value={freeKey} onChange={(e) => setFreeKey(e.target.value)} placeholder="예: 갑" required /></label>
        </div>
      )}
      <p className="small">키: <span className="mono">{cat}/{key || "—"}</span></p>
      <label>문장
        <textarea rows={8} value={body} onChange={(e) => setBody(e.target.value)} required />
      </label>
      {error && <p className="error">{error}</p>}
      <button className="primary" disabled={busy || !key || !body.trim()}>초안으로 저장</button>
    </form>
  );
}
