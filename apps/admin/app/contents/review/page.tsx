"use client";

import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { api } from "@/lib/api";
import { Content, ContentStatus, Page, STATUS_LABEL } from "@/lib/types";
import { MENU_ORDER, ReviewGroup, groupId, groupLabel, lint } from "@/lib/review";

// 문장 검수: 묶음(메뉴별 문장 종류)을 고르고, 초안을 한 장씩 넘기며 읽고·고치고·게시한다.

async function loadGroup(category: string, prefix: string): Promise<Content[]> {
  const out: Content[] = [];
  for (let page = 1; ; page++) {
    const p = new URLSearchParams({ category, prefix, size: "200", page: String(page) });
    const r = await api<Page<Content>>(`/admin/contents?${p}`);
    out.push(...r.items);
    if (out.length >= r.total || !r.items.length) return out;
  }
}

const pending = (g: ReviewGroup) => g.draft + g.reviewed;
const pct = (a: number, b: number) => (b ? Math.round((a / b) * 100) : 0);

export default function ReviewPage() {
  const [groups, setGroups] = useState<ReviewGroup[] | null>(null);
  const [active, setActive] = useState<string | null>(null);
  const [error, setError] = useState("");

  const loadSummary = useCallback(async () => {
    try {
      setGroups(await api<ReviewGroup[]>("/admin/contents/review-summary"));
      setError("");
    } catch (e) {
      setError((e as Error).message);
    }
  }, []);

  useEffect(() => {
    setActive(new URLSearchParams(location.search).get("g"));
    loadSummary();
    const onPop = () => setActive(new URLSearchParams(location.search).get("g"));
    window.addEventListener("popstate", onPop);
    return () => window.removeEventListener("popstate", onPop);
  }, [loadSummary]);

  function open(id: string | null) {
    const url = new URL(location.href);
    if (id) url.searchParams.set("g", id);
    else url.searchParams.delete("g");
    history.pushState(null, "", url);
    setActive(id);
    if (!id) loadSummary();
  }

  if (error) return <p className="error">{error}</p>;
  if (!groups) return <p className="muted">불러오는 중…</p>;

  const g = active ? groups.find((x) => groupId(x) === active) : null;
  if (active && g) return <Reviewer key={active} group={g} groups={groups} onBack={() => open(null)} onOpen={open} onChanged={loadSummary} />;
  return <GroupList groups={groups} onOpen={open} />;
}

function GroupList({ groups, onOpen }: { groups: ReviewGroup[]; onOpen: (id: string) => void }) {
  const [onlyLeft, setOnlyLeft] = useState(true);
  const total = groups.reduce((a, g) => a + g.keys, 0);
  const live = groups.reduce((a, g) => a + g.live_keys, 0);
  const left = groups.reduce((a, g) => a + pending(g), 0);

  const byMenu = new Map<string, ReviewGroup[]>();
  for (const g of groups) {
    if (onlyLeft && !pending(g)) continue;
    const m = groupLabel(g.prefix).menu;
    byMenu.set(m, [...(byMenu.get(m) ?? []), g]);
  }
  const menus = [...byMenu.keys()].sort((a, b) => MENU_ORDER.indexOf(a) - MENU_ORDER.indexOf(b));
  const firstLeft = menus.flatMap((m) => byMenu.get(m)!).find((g) => pending(g) > 0);

  return (
    <div>
      <div className="head">
        <h1>문장 검수</h1>
        {firstLeft && (
          <button className="primary" onClick={() => onOpen(groupId(firstLeft))}>
            남은 문장부터 검수하기
          </button>
        )}
      </div>
      <p className="muted small">
        묶음을 골라 초안을 한 장씩 읽고, 고칠 곳은 고친 뒤 <b>게시</b>를 누르세요. 게시한 문장은 바로 앱에 나가요.
        한꺼번에 올릴 때는 <Link href="/contents">운세 문장</Link> 화면의 <b>검색 결과 모두 게시</b>를 그대로 쓸 수 있어요.
      </p>

      <div className="review-total card">
        <div>
          앱에 나가는 문장 <b>{live.toLocaleString("ko-KR")}</b> / {total.toLocaleString("ko-KR")}개 ({pct(live, total)}%) · 검수할 문장{" "}
          <b>{left.toLocaleString("ko-KR")}</b>개
        </div>
        <div className="progress big"><div style={{ width: `${pct(live, total)}%` }} /></div>
      </div>

      <label className="check small">
        <input type="checkbox" checked={onlyLeft} onChange={(e) => setOnlyLeft(e.target.checked)} /> 검수할 문장이 남은 묶음만 보기
      </label>
      {!menus.length && <p className="ok">검수할 문장이 없어요. 모두 끝났어요!</p>}

      {menus.map((m) => (
        <div key={m}>
          <h3>{m}</h3>
          <table className="table review-groups">
            <thead>
              <tr>
                <th>묶음</th>
                <th>검수할 문장</th>
                <th>앱에 나가는 문장</th>
                <th></th>
              </tr>
            </thead>
            <tbody>
              {byMenu.get(m)!.map((g) => {
                const l = groupLabel(g.prefix);
                return (
                  <tr key={groupId(g)} onClick={() => onOpen(groupId(g))}>
                    <td>
                      {l.name} <span className="mono muted">{g.category === "fortune" ? g.prefix : groupId(g)}</span>
                    </td>
                    <td>
                      {pending(g) ? (
                        <>
                          <b>{pending(g)}</b>
                          <span className="small muted"> (초안 {g.draft}{g.reviewed ? ` · 검수 완료 ${g.reviewed}` : ""})</span>
                        </>
                      ) : (
                        <span className="ok">끝</span>
                      )}
                    </td>
                    <td className="nowrap">
                      <div className="progress"><div style={{ width: `${pct(g.live_keys, g.keys)}%` }} /></div>
                      <span className="small">{g.live_keys} / {g.keys}</span>
                    </td>
                    <td><button>{pending(g) ? "검수 시작" : "다시 보기"}</button></td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      ))}
    </div>
  );
}

type Done = "published" | "reviewed" | "skipped";

function Reviewer({
  group, groups, onBack, onOpen, onChanged,
}: {
  group: ReviewGroup;
  groups: ReviewGroup[];
  onBack: () => void;
  onOpen: (id: string) => void;
  onChanged: () => void;
}) {
  const label = groupLabel(group.prefix);
  const [rows, setRows] = useState<Content[] | null>(null);
  const [queueIds, setQueueIds] = useState<number[]>([]);
  const [idx, setIdx] = useState(0);
  const [done, setDone] = useState<Record<number, Done>>({});
  const [body, setBody] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [showAll, setShowAll] = useState(false);
  const area = useRef<HTMLTextAreaElement>(null);

  useEffect(() => {
    loadGroup(group.category, group.prefix)
      .then((r) => {
        setRows(r);
        // 검수할 것(초안·검수 완료)만 키 순서로. 처음 연 순서를 끝까지 유지한다
        const q = r.filter((c) => c.status !== "published").sort((a, b) => a.key.localeCompare(b.key, "ko") || a.version - b.version);
        setQueueIds(q.map((c) => c.id));
        setIdx(0);
      })
      .catch((e) => setError((e as Error).message));
  }, [group.category, group.prefix]);

  const byId = useMemo(() => new Map((rows ?? []).map((c) => [c.id, c])), [rows]);
  const cur = queueIds[idx] !== undefined ? byId.get(queueIds[idx]) : undefined;

  useEffect(() => {
    setBody(cur?.body ?? "");
    setError("");
    area.current?.focus();
  }, [cur?.id]); // eslint-disable-line react-hooks/exhaustive-deps

  // 지금 앱에 나가는 버전(같은 키의 게시 중 가장 높은 버전), 묶음 평균 길이, 같은 글 찾기
  const live = useMemo(() => {
    if (!cur || !rows) return null;
    return rows.filter((c) => c.key === cur.key && c.status === "published" && c.id !== cur.id).sort((a, b) => b.version - a.version)[0] ?? null;
  }, [cur, rows]);
  const avgLen = useMemo(() => {
    const r = rows ?? [];
    return r.length ? r.reduce((a, c) => a + c.body.length, 0) / r.length : 0;
  }, [rows]);
  const dupKeys = useMemo(() => {
    if (!cur || !rows) return [];
    const t = body.trim();
    return [...new Set(rows.filter((c) => c.key !== cur.key && c.body.trim() === t).map((c) => c.key))];
  }, [cur, rows, body]);
  const hints = cur ? lint(cur.key, body, avgLen, dupKeys) : [];

  const changed = !!cur && body.trim() !== cur.body;
  const doneCount = queueIds.filter((id) => done[id] && done[id] !== "skipped").length;

  // 아직 손대지 않은 다음 문장 번호. 없으면 queueIds.length (끝 화면)
  function nextOpen(d: Record<number, Done>, from: number) {
    const n = queueIds.length;
    for (let k = 1; k < n; k++) {
      const j = (from + k) % n;
      if (!d[queueIds[j]]) return j;
    }
    return n;
  }

  async function act(status: ContentStatus) {
    if (!cur || busy) return;
    const text = body.trim();
    if (!text) return setError("문장이 비어 있어요.");
    setBusy(true);
    setError("");
    try {
      const json: { body?: string; status: ContentStatus } = { status };
      if (changed) json.body = text;
      const saved = await api<Content>(`/admin/contents/${cur.id}`, { method: "PUT", json });
      setRows((r) => (r ?? []).map((c) => (c.id === saved.id ? saved : c)));
      const nd = { ...done, [cur.id]: status as Done };
      setDone(nd);
      onChanged();
      setIdx(nextOpen(nd, idx));
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  }

  function skip() {
    if (!cur) return;
    const nd: Record<number, Done> = done[cur.id] ? done : { ...done, [cur.id]: "skipped" };
    setDone(nd);
    setIdx(nextOpen(nd, idx));
  }

  async function publishRest() {
    const rest = queueIds.filter((id) => !done[id] || done[id] === "skipped").length;
    if (!confirm(`이 묶음(${label.name})에 남은 ${rest}건을 읽지 않고 모두 게시할까요? 바로 앱에 나가요.`)) return;
    try {
      const r = await api<{ published: number }>("/admin/contents/publish-all", {
        method: "POST",
        json: { category: group.category, q: `${group.prefix}:` },
      });
      const nd = { ...done };
      for (const id of queueIds) if (!nd[id] || nd[id] === "skipped") nd[id] = "published";
      setDone(nd);
      setIdx(queueIds.length);
      onChanged();
      alertOk(`${r.published}건을 게시했어요.`);
    } catch (e) {
      setError((e as Error).message);
    }
  }
  const [okMsg, setOkMsg] = useState("");
  function alertOk(m: string) {
    setOkMsg(m);
    setTimeout(() => setOkMsg(""), 4000);
  }

  // 단축키: Ctrl(⌘)+Enter 게시, Ctrl(⌘)+→ 건너뛰기, Ctrl(⌘)+← 이전
  useEffect(() => {
    function onKey(e: KeyboardEvent) {
      if (!(e.ctrlKey || e.metaKey)) return;
      if (e.key === "Enter") { e.preventDefault(); act("published"); }
      else if (e.key === "ArrowRight") { e.preventDefault(); skip(); }
      else if (e.key === "ArrowLeft") { e.preventDefault(); setIdx((i) => Math.max(0, i - 1)); }
    }
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  });

  // 목록과 같은 순서(메뉴 순)로 다음 남은 묶음
  const ordered = [...groups].sort((a, b) => MENU_ORDER.indexOf(groupLabel(a.prefix).menu) - MENU_ORDER.indexOf(groupLabel(b.prefix).menu));
  const me = ordered.findIndex((g) => groupId(g) === groupId(group));
  const nextGroup = [...ordered.slice(me + 1), ...ordered.slice(0, me)].find((g) => pending(g) > 0);
  const total = queueIds.length;

  return (
    <div className="review">
      <div className="head">
        <div>
          <button className="link" onClick={onBack}>← 묶음 목록</button>
          <h1>{label.menu} · {label.name}</h1>
          {label.shape && <div className="small muted">키 모양: <span className="mono">{label.shape}</span></div>}
        </div>
        <div className="review-count">
          <div>
            <b>{doneCount}</b> / {total}건 처리 · 이 묶음 앱에 나가는 문장 {group.live_keys} / {group.keys}
          </div>
          <div className="progress big"><div style={{ width: `${pct(doneCount, total)}%` }} /></div>
        </div>
      </div>

      {okMsg && <p className="ok">{okMsg}</p>}
      {error && <p className="error pre">{error}</p>}
      {!rows && !error && <p className="muted">불러오는 중…</p>}

      {rows && !total && <p className="ok">이 묶음에는 검수할 문장이 없어요.</p>}

      {rows && total > 0 && !cur && (
        <div className="card review-end">
          <h2>이 묶음 검수를 마쳤어요</h2>
          <p>
            게시 {Object.values(done).filter((d) => d === "published").length}건 · 검수 완료 {Object.values(done).filter((d) => d === "reviewed").length}건 ·
            건너뜀 {queueIds.filter((id) => !done[id] || done[id] === "skipped").length}건
          </p>
          <div className="actions">
            {queueIds.some((id) => done[id] === "skipped") && (
              <button onClick={() => setIdx(queueIds.findIndex((id) => done[id] === "skipped"))}>건너뛴 문장 다시 보기</button>
            )}
            {nextGroup && (
              <button className="primary" onClick={() => onOpen(groupId(nextGroup))}>
                다음 묶음: {groupLabel(nextGroup.prefix).menu} · {groupLabel(nextGroup.prefix).name} ({pending(nextGroup)}건)
              </button>
            )}
            <button onClick={onBack}>묶음 목록</button>
          </div>
        </div>
      )}

      {cur && (
        <div className="card review-card">
          <div className="review-meta">
            <span className="small muted">{idx + 1}번째 / {total}</span>
            <span className="chips">
              {cur.key.split(":").map((p, i) => <span key={i} className="chip">{p}</span>)}
            </span>
            <span className={`badge ${cur.status}`}>{STATUS_LABEL[cur.status]}</span>
            <span className="small muted">v{cur.version}</span>
            {done[cur.id] && done[cur.id] !== "skipped" && <span className="ok small">이번에 {done[cur.id] === "published" ? "게시함" : "검수 완료함"}</span>}
          </div>

          {live && (
            <div className="live-box">
              <div className="small muted">지금 앱에 나가는 글 (v{live.version})</div>
              <div className="pre">{live.body}</div>
            </div>
          )}

          <textarea
            ref={area}
            className="review-text"
            rows={Math.min(18, Math.max(6, Math.ceil(body.length / 60) + 2))}
            value={body}
            onChange={(e) => setBody(e.target.value)}
            disabled={cur.status === "published"}
          />
          <div className="small muted">
            {body.trim().length}자 (묶음 평균 {Math.round(avgLen)}자){changed && <b className="warn"> · 고친 글은 게시할 때 함께 저장돼요</b>}
          </div>

          {hints.length > 0 && (
            <ul className="hints">
              {hints.map((h) => <li key={h}>{h}</li>)}
            </ul>
          )}

          <div className="actions review-actions">
            {cur.status !== "published" && (
              <button className="primary" disabled={busy || !body.trim()} onClick={() => act("published")}>
                {changed ? "고쳐서 게시" : "게시"} <span className="kbd">Ctrl+Enter</span>
              </button>
            )}
            {cur.status === "draft" && (
              <button disabled={busy || !body.trim()} onClick={() => act("reviewed")} title="앱에는 아직 안 나가요">
                {changed ? "고쳐서 검수 완료만" : "검수 완료만"}
              </button>
            )}
            <button disabled={busy} onClick={skip}>건너뛰기 <span className="kbd">Ctrl+→</span></button>
            <button disabled={busy || idx === 0} onClick={() => setIdx(idx - 1)}>이전 <span className="kbd">Ctrl+←</span></button>
            {changed && <button className="link" onClick={() => setBody(cur.body)}>고친 것 되돌리기</button>}
          </div>
        </div>
      )}

      {rows && total > 0 && (
        <div className="review-foot">
          <button className="link" onClick={() => setShowAll(!showAll)}>{showAll ? "문장 목록 접기" : `이 묶음 문장 목록 (${total}건)`}</button>
          {queueIds.some((id) => !done[id] || done[id] === "skipped") && (
            <button className="link" onClick={publishRest}>남은 문장 모두 게시</button>
          )}
          {showAll && (
            <ol className="review-list">
              {queueIds.map((id, i) => {
                const c = byId.get(id)!;
                const d = done[id];
                return (
                  <li key={id} className={i === idx ? "sel" : ""} onClick={() => setIdx(i)}>
                    <span className={`dot ${d ?? "todo"}`} title={d ? { published: "게시함", reviewed: "검수 완료함", skipped: "건너뜀" }[d] : "아직"} />
                    <span className="mono">{c.key}</span> <span className="muted clip1">{c.body}</span>
                  </li>
                );
              })}
            </ol>
          )}
        </div>
      )}
    </div>
  );
}
