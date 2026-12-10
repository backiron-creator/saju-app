"use client";

import { useCallback, useEffect, useState } from "react";
import { api } from "@/lib/api";
import { AiSettings, AiUsage } from "@/lib/types";

const MODES = [
  { v: "off", label: "숨김", help: "앱에서 AI 상담 메뉴가 '곧 출시'로만 보여요." },
  { v: "admin", label: "운영자만 시험", help: "운영자 계정에만 상담이 열려요(지금 기본값). 만세력 기준값 검증 전까지 이 상태로 두세요." },
  { v: "beta", label: "시험 회원에게만", help: "운영자와 아래 '시험 회원'에 적은 이메일의 회원에게만 열려요. 지인·가족에게 먼저 써 보게 할 때 좋아요." },
  { v: "on", label: "모두에게 공개", help: "모든 회원이 포인트로 상담할 수 있어요(첫 질문 무료 설정 적용)." },
] as const;

export default function AiPage() {
  const [c, setC] = useState<AiSettings | null>(null);
  const [u, setU] = useState<AiUsage | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");
  const [testers, setTesters] = useState("");

  const load = useCallback(() => {
    api<AiSettings>("/admin/ai/settings")
      .then((v) => {
        setC(v);
        setTesters(v.testers.join("\n"));
      })
      .catch((e) => setError((e as Error).message));
    api<AiUsage>("/admin/ai/usage?days=30").then(setU).catch((e) => setError((e as Error).message));
  }, []);
  useEffect(load, [load]);

  if (error && !c) return <p className="error">{error}</p>;
  if (!c) return <p className="muted">불러오는 중…</p>;

  const num = (v: string) => Math.max(0, Math.floor(Number(v) || 0));

  async function save() {
    if (!c) return;
    setError("");
    setMsg("");
    if (c.mode === "on" && !confirm("모든 회원에게 AI 상담을 엽니다. 만세력 기준값 검증을 마쳤나요?")) return;
    const list = testers.split(/[\s,]+/).map((t) => t.trim()).filter(Boolean);
    if (c.mode === "beta" && list.length === 0 && !confirm("시험 회원 이메일이 비어 있어요. 이대로면 운영자만 쓸 수 있어요. 저장할까요?")) return;
    try {
      const v = await api<AiSettings>("/admin/ai/settings", {
        method: "PUT",
        json: {
          mode: c.mode,
          price: c.price,
          daily_limit: c.daily_limit,
          free_questions: c.free_questions,
          total_daily_limit: c.total_daily_limit,
          testers: list,
        },
      });
      setC(v);
      setTesters(v.testers.join("\n"));
      setMsg("저장했어요. 앱은 화면을 다시 열면 새 값으로 보여요.");
      load();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  const days = u?.days.filter((d) => d.questions > 0).reverse() ?? [];

  return (
    <div style={{ maxWidth: 760 }}>
      <div className="head">
        <h1>AI 상담</h1>
      </div>
      {!c.ready && (
        <p className="warn small">
          서버에 AI 키가 없어 상담이 &lsquo;준비 중&rsquo;으로 보여요. 서버의 infra/.env 에 SAJU_ANTHROPIC_API_KEY=... 를 넣고 서버를 다시
          켜 주세요(안내서 docs/ai-chat.md).
        </p>
      )}
      {error && <p className="error">{error}</p>}
      {msg && <p className="ok">{msg}</p>}
      <p className="muted small">
        모델: <span className="mono">{c.model}</span> · AI 는 서버가 계산한 사주 자료만 보고 답해요. 대화 내용은 개인정보라 이 화면에서 보지 않아요.
      </p>

      <h3>공개 범위</h3>
      {MODES.map((m) => (
        <label key={m.v} style={{ display: "block", margin: "6px 0" }}>
          <input type="radio" name="mode" checked={c.mode === m.v} onChange={() => setC({ ...c, mode: m.v })} style={{ width: "auto", marginRight: 6 }} />
          <b>{m.label}</b> <span className="muted small">{m.help}</span>
        </label>
      ))}

      {c.mode === "beta" && (
        <>
          <h3>시험 회원</h3>
          <p className="muted small">앱에 가입한 이메일을 한 줄에 하나씩 적어 주세요(최대 200명). 운영자 계정은 적지 않아도 열려요.</p>
          <textarea rows={5} value={testers} onChange={(e) => setTesters(e.target.value)} placeholder={"friend@example.com\nfamily@example.com"} style={{ width: "100%" }} />
        </>
      )}

      <h3>가격과 한도</h3>
      <table className="table">
        <tbody>
          <tr>
            <td>질문 하나에 드는 포인트</td>
            <td className="muted small">0 이면 무료. AI 가 답하지 못하면 자동으로 돌려줘요.</td>
            <td style={{ width: 120 }}>
              <input type="number" min={0} value={c.price} onChange={(e) => setC({ ...c, price: num(e.target.value) })} />
            </td>
          </tr>
          <tr>
            <td>첫 질문 무료</td>
            <td className="muted small">한 사람 처음 몇 개의 질문을 포인트 없이 받을지. 답을 못 받은 질문은 세지 않아요. 0 이면 처음부터 포인트.</td>
            <td style={{ width: 120 }}>
              <input type="number" min={0} value={c.free_questions} onChange={(e) => setC({ ...c, free_questions: num(e.target.value) })} />
            </td>
          </tr>
          <tr>
            <td>한 사람 하루 질문 수</td>
            <td className="muted small">0 이면 제한 없음. 비용이 갑자기 늘지 않게 막아 줘요.</td>
            <td style={{ width: 120 }}>
              <input type="number" min={0} value={c.daily_limit} onChange={(e) => setC({ ...c, daily_limit: num(e.target.value) })} />
            </td>
          </tr>
          <tr>
            <td>모든 회원 합쳐 하루 질문 수</td>
            <td className="muted small">
              비용 안전장치. 넘으면 그날은 &lsquo;상담 마감&rsquo;으로 안내하고 포인트는 쓰지 않아요(운영자는 막지 않음). 0 이면 제한 없음. 오늘 지금까지 {c.total_today}개.
            </td>
            <td style={{ width: 120 }}>
              <input type="number" min={0} value={c.total_daily_limit} onChange={(e) => setC({ ...c, total_daily_limit: num(e.target.value) })} />
            </td>
          </tr>
        </tbody>
      </table>
      <div className="actions">
        <button className="primary" onClick={save}>
          저장
        </button>
      </div>

      {u && (
        <>
          <h3>최근 30일 사용량</h3>
          <p className="small">
            질문 {u.total.questions}개 · 받은 포인트 {u.total.points}P · AI 비용 약 ${u.total.cost_usd.toFixed(2)} · 지금까지 대화 {u.total.chats}개
          </p>
          {days.length === 0 ? (
            <p className="muted small">아직 상담 기록이 없어요.</p>
          ) : (
            <table className="table">
              <thead>
                <tr>
                  <th>날짜</th>
                  <th>질문</th>
                  <th>쓴 사람</th>
                  <th>답 못함</th>
                  <th>포인트</th>
                  <th>토큰</th>
                  <th>비용(달러, 대략)</th>
                </tr>
              </thead>
              <tbody>
                {days.map((d) => (
                  <tr key={d.date}>
                    <td>{d.date}</td>
                    <td>{d.questions}</td>
                    <td>{d.users}</td>
                    <td>{d.refused}</td>
                    <td>{d.points}P</td>
                    <td>{d.tokens.toLocaleString()}</td>
                    <td>${d.cost_usd.toFixed(3)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </>
      )}
    </div>
  );
}
