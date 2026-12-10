"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { api } from "@/lib/api";
import { OunwanAdmin, OunwanSettings } from "@/lib/types";

/** 오운완(오늘의 운세 완료) 출석 이벤트: 켜기·기간·연속 보상표·이달 목표, 최근 도장 현황 */
export default function OunwanPage() {
  const [d, setD] = useState<OunwanAdmin | null>(null);
  const [c, setC] = useState<OunwanSettings | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  useEffect(() => {
    api<OunwanAdmin>("/admin/ounwan")
      .then((r) => {
        setD(r);
        setC(r.settings);
      })
      .catch((e) => setError((e as Error).message));
  }, []);

  if (error && !c) return <p className="error">{error}</p>;
  if (!d || !c) return <p className="muted">불러오는 중…</p>;

  const num = (v: string) => Math.max(0, Math.floor(Number(v) || 0));
  const setM = (i: number, k: "days" | "points", v: string) =>
    setC({ ...c, milestones: c.milestones.map((m, j) => (j === i ? { ...m, [k]: num(v) } : m)) });

  async function save() {
    if (!c) return;
    setError("");
    setMsg("");
    try {
      const r = await api<OunwanAdmin>("/admin/ounwan", { method: "PUT", json: { ...c, start: c.start || null, end: c.end || null } });
      setD(r);
      setC(r.settings);
      setMsg("저장했어요. 앱은 출석 화면을 다시 열면 새 보상표로 보여요.");
    } catch (e) {
      setError((e as Error).message);
    }
  }

  const max = Math.max(1, ...d.daily.map((x) => x.total));
  const today = d.daily[d.daily.length - 1];
  const pts = (k: string) => d.month_points[k]?.points ?? 0;
  const last = Math.max(0, ...c.milestones.map((m) => m.days));

  return (
    <div style={{ maxWidth: 760 }}>
      <div className="head">
        <h1>오운완 이벤트</h1>
      </div>
      <p className="muted small">
        회원이 앱에서 오늘의 운세를 보면 출석 도장이 찍혀요(오운완 = 오늘의 운세 완료). 하루 출석 포인트는{" "}
        <Link href="/billing/settings">결제 설정</Link>의 &lsquo;출석 하루 포인트&rsquo;를 그대로 쓰고, 이벤트가 켜져 있는 동안은
        결제 설정의 &lsquo;연속 출석 며칠마다&rsquo; 보너스 대신 아래 연속 보상표를 씁니다.
      </p>

      <div className="tiles">
        <div className="tile">
          <div className="muted small">지금 상태</div>
          <div className="tile-num" style={{ fontSize: 20 }}>{d.active ? "진행 중" : "꺼짐"}</div>
          <div className="muted small">{d.settings.start || d.settings.end ? `${d.settings.start ?? "처음"} ~ ${d.settings.end ?? "계속"}` : "기간 없이 늘"}</div>
        </div>
        <div className="tile">
          <div className="muted small">오늘 도장</div>
          <div className="tile-num">{today?.total ?? 0}</div>
          <div className="muted small">운세 보고 찍음 {today?.fortune ?? 0}</div>
        </div>
        <div className="tile">
          <div className="muted small">이번 달 준 포인트</div>
          <div className="tile-num">{(pts("attendance") + pts("streak") + pts("ounwan")).toLocaleString("ko-KR")}P</div>
          <div className="muted small">
            하루 출석 {pts("attendance")} · 오운완 보상 {pts("ounwan")} · 예전 연속 {pts("streak")}
          </div>
        </div>
      </div>

      <h3>최근 {d.daily.length}일 도장</h3>
      <div className="bars card">
        {d.daily.map((x) => (
          <div key={x.date} className="bar" title={`${x.date} · ${x.total}명 (운세 보고 ${x.fortune}명)`}>
            <span className="bar-n small">{x.total || ""}</span>
            <span className="bar-fill" style={{ height: `${(x.total / max) * 100}%` }} />
            <span className="bar-d small muted">{x.date.slice(5).replace("-", "/")}</span>
          </div>
        ))}
      </div>

      {error && <p className="error">{error}</p>}
      {msg && <p className="ok">{msg}</p>}

      <h3>설정</h3>
      <table className="table">
        <tbody>
          <tr>
            <td>이벤트 켜기</td>
            <td>
              <label>
                <input type="checkbox" checked={c.enabled} onChange={(e) => setC({ ...c, enabled: e.target.checked })} style={{ width: "auto", marginRight: 6 }} />
                켜짐
              </label>
              <div className="muted small">끄면 예전 출석하기(버튼으로 도장, 결제 설정의 연속 보너스)로 돌아가요.</div>
            </td>
          </tr>
          <tr>
            <td>앱에 보일 이름</td>
            <td>
              <input value={c.title} maxLength={30} onChange={(e) => setC({ ...c, title: e.target.value })} />
            </td>
          </tr>
          <tr>
            <td>기간</td>
            <td>
              <input type="date" value={c.start ?? ""} onChange={(e) => setC({ ...c, start: e.target.value || null })} style={{ width: 170 }} /> ~{" "}
              <input type="date" value={c.end ?? ""} onChange={(e) => setC({ ...c, end: e.target.value || null })} style={{ width: 170 }} />
              <div className="muted small">비워 두면 기간 없이 계속해요. 날짜는 한국 날짜, 종료일 당일까지 포함.</div>
            </td>
          </tr>
          <tr>
            <td>이달 목표</td>
            <td>
              한 달에{" "}
              <input type="number" min={0} max={31} value={c.month_goal_days} onChange={(e) => setC({ ...c, month_goal_days: num(e.target.value) })} style={{ width: 80 }} />
              일 도장을 모으면{" "}
              <input type="number" min={0} value={c.month_goal_points} onChange={(e) => setC({ ...c, month_goal_points: num(e.target.value) })} style={{ width: 90 }} />
              P (0이면 없음, 달마다 한 번)
            </td>
          </tr>
        </tbody>
      </table>

      <h3>연속 보상표</h3>
      <p className="muted small">연속으로 도장을 찍은 날이 아래 일수가 되는 날, 하루 출석 포인트에 더해 줘요. 하루라도 빠지면 1일부터 다시 셉니다.</p>
      <table className="table">
        <thead>
          <tr>
            <th>연속 일수</th>
            <th>보상 포인트</th>
            <th />
          </tr>
        </thead>
        <tbody>
          {c.milestones.map((m, i) => (
            <tr key={i}>
              <td style={{ width: 160 }}>
                <input type="number" min={1} value={m.days} onChange={(e) => setM(i, "days", e.target.value)} />
              </td>
              <td style={{ width: 160 }}>
                <input type="number" min={0} value={m.points} onChange={(e) => setM(i, "points", e.target.value)} />
              </td>
              <td>
                <button className="link" onClick={() => setC({ ...c, milestones: c.milestones.filter((_, j) => j !== i) })}>
                  빼기
                </button>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
      <div className="actions" style={{ justifyContent: "flex-start" }}>
        <button onClick={() => setC({ ...c, milestones: [...c.milestones, { days: last + 7, points: 5 }] })}>단계 더하기</button>
      </div>
      <label style={{ display: "block", margin: "10px 0" }}>
        <input type="checkbox" checked={c.repeat} onChange={(e) => setC({ ...c, repeat: e.target.checked })} style={{ width: "auto", marginRight: 6 }} />
        마지막 단계({last}일)를 넘기면 보상표를 처음부터 다시 돌기
        <span className="muted small"> (예: {last + (c.milestones[0]?.days ?? 0)}일째에 첫 단계 보상을 다시 줘요)</span>
      </label>

      <div className="actions">
        <button className="primary" onClick={save}>
          저장
        </button>
      </div>
    </div>
  );
}
