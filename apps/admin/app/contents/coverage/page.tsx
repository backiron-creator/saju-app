"use client";

import Link from "next/link";
import { useEffect, useMemo, useState } from "react";
import { api } from "@/lib/api";
import { Content, FortuneRules, Page, PERIOD_LABEL } from "@/lib/types";

// 계획서: 십성 10 × 분야 5 × 등급 3 × 변형 3. 칸마다 게시 중인 변형이 3개면 다 찬 것
const TARGET = 3;

type Cell = { published: number; pending: number };

async function loadAll(category: string): Promise<Content[]> {
  const out: Content[] = [];
  for (let page = 1; ; page++) {
    const r = await api<Page<Content>>(`/admin/contents?category=${category}&size=200&page=${page}`);
    out.push(...r.items);
    if (out.length >= r.total || !r.items.length) return out;
  }
}

export default function CoveragePage() {
  const [rules, setRules] = useState<FortuneRules | null>(null);
  const [rows, setRows] = useState<Content[] | null>(null);
  const [period, setPeriod] = useState("daily");
  const [error, setError] = useState("");

  useEffect(() => {
    api<FortuneRules>("/admin/fortune-rules")
      .then(async (r) => {
        setRules(r);
        setRows(await loadAll(r.category));
      })
      .catch((e) => setError((e as Error).message));
  }, []);

  // 기본 키(변형 번호 뺀 것)별로: 게시 중인 변형 수, 아직 검수·게시 안 된 변형 수
  const cells = useMemo(() => {
    const m = new Map<string, Cell>();
    if (!rows) return m;
    const byKey = new Map<string, Set<string>>();
    for (const c of rows) {
      const s = byKey.get(c.key) ?? new Set();
      s.add(c.status);
      byKey.set(c.key, s);
    }
    for (const [key, statuses] of byKey) {
      const base = /:\d+$/.test(key) ? key.replace(/:\d+$/, "") : key;
      const cell = m.get(base) ?? { published: 0, pending: 0 };
      if (statuses.has("published")) cell.published++;
      else cell.pending++;
      m.set(base, cell);
    }
    return m;
  }, [rows]);

  if (error) return <p className="error">{error}</p>;
  if (!rules || !rows) return <p className="muted">불러오는 중…</p>;

  const rowLabels = period === "weekly" ? [""] : rules.ten_gods;
  const cols = rules.fields.flatMap((f) => rules.grades.map((g) => ({ f, g })));
  let full = 0, total = 0, pub = 0;
  for (const r of rowLabels)
    for (const { f, g } of cols) {
      const c = cells.get([period, r || null, f, g].filter(Boolean).join(":"));
      total++;
      pub += Math.min(c?.published ?? 0, TARGET);
      if ((c?.published ?? 0) >= TARGET) full++;
    }

  return (
    <div>
      <h1>문장 현황표</h1>
      <p className="muted small">
        칸의 숫자는 <b>게시 중인 변형 수 / {TARGET}</b> 입니다. 괄호 안은 아직 게시 전(초안·검수 완료)인 변형 수예요. 칸을 누르면 그
        문장들로 이동합니다. 월간·연간 문장이 없으면 앱은 같은 십성·분야·등급의 오늘 문장을 대신 씁니다.
      </p>
      <div className="tabs">
        {Object.entries(PERIOD_LABEL).map(([k, v]) => (
          <button key={k} className={period === k ? "on" : ""} onClick={() => setPeriod(k)}>
            {v}
          </button>
        ))}
      </div>
      <p>
        다 찬 칸 <b>{full}</b> / {total} · 게시 문장 <b>{pub}</b> / {total * TARGET}
      </p>
      <div className="scroll">
        <table className="table matrix">
          <thead>
            <tr>
              <th rowSpan={2}>{period === "weekly" ? "" : "십성"}</th>
              {rules.fields.map((f) => (
                <th key={f} colSpan={rules.grades.length}>{f}</th>
              ))}
            </tr>
            <tr>
              {cols.map(({ f, g }) => (
                <th key={f + g} className="small">{g}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rowLabels.map((r) => (
              <tr key={r}>
                <th>{r || "주간"}</th>
                {cols.map(({ f, g }) => {
                  const key = [period, r || null, f, g].filter(Boolean).join(":");
                  const c = cells.get(key) ?? { published: 0, pending: 0 };
                  const cls = c.published >= TARGET ? "full" : c.published > 0 ? "part" : "empty";
                  return (
                    <td key={key} className={cls}>
                      <Link href={`/contents?q=${encodeURIComponent(key)}`} title={key}>
                        {c.published}
                        {c.pending > 0 && <span className="small"> ({c.pending})</span>}
                      </Link>
                    </td>
                  );
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
