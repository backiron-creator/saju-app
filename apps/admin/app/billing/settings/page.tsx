"use client";

import { useEffect, useState } from "react";
import { api } from "@/lib/api";
import { BillingSettings, won } from "@/lib/types";

const PAYWALL = [
  { v: "off", label: "꺼짐", help: "모든 풀이를 무료로 보여 줍니다(지금 기본값)." },
  { v: "admin", label: "운영자만 시험", help: "운영자 계정에만 잠금이 보여요. 앱에서 시험 충전으로 흐름을 확인할 때." },
  { v: "on", label: "켜짐", help: "모든 회원에게 유료 풀이가 잠겨요. 구글 결제가 준비된 뒤 켜세요." },
] as const;

export default function BillingSettingsPage() {
  const [c, setC] = useState<BillingSettings | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  useEffect(() => {
    api<BillingSettings>("/admin/billing/settings").then(setC).catch((e) => setError((e as Error).message));
  }, []);

  if (error && !c) return <p className="error">{error}</p>;
  if (!c) return <p className="muted">불러오는 중…</p>;

  const num = (v: string) => Math.max(0, Math.floor(Number(v) || 0));

  async function save() {
    if (!c) return;
    setError("");
    setMsg("");
    if (c.paywall === "on" && !confirm("모든 회원에게 유료 풀이를 잠급니다. 구글 결제가 준비됐나요?")) return;
    try {
      const body = {
        paywall: c.paywall,
        items: Object.fromEntries(Object.entries(c.items).map(([k, v]) => [k, v.price])),
        bonus: c.bonus,
        products: Object.fromEntries(c.products.map((p) => [p.id, { points: p.points, price_krw: p.price_krw }])),
      };
      setC(await api<BillingSettings>("/admin/billing/settings", { method: "PUT", json: body }));
      setMsg("저장했어요. 앱은 화면을 다시 열면 새 값으로 보여요.");
    } catch (e) {
      setError((e as Error).message);
    }
  }

  return (
    <div style={{ maxWidth: 720 }}>
      <div className="head">
        <h1>결제 설정</h1>
      </div>
      {error && <p className="error">{error}</p>}
      {msg && <p className="ok">{msg}</p>}

      <h3>유료 잠금</h3>
      {PAYWALL.map((p) => (
        <label key={p.v} style={{ display: "block", margin: "6px 0" }}>
          <input
            type="radio"
            name="paywall"
            checked={c.paywall === p.v}
            onChange={() => setC({ ...c, paywall: p.v })}
            style={{ width: "auto", marginRight: 6 }}
          />
          <b>{p.label}</b> <span className="muted small">{p.help}</span>
        </label>
      ))}

      <h3>풀이 가격 (포인트)</h3>
      <table className="table">
        <tbody>
          {Object.entries(c.items).map(([k, it]) => (
            <tr key={k}>
              <td>{it.label}</td>
              <td className="muted small">{it.per}</td>
              <td style={{ width: 120 }}>
                <input
                  type="number"
                  min={0}
                  value={it.price}
                  onChange={(e) => setC({ ...c, items: { ...c.items, [k]: { ...it, price: num(e.target.value) } } })}
                />
              </td>
            </tr>
          ))}
        </tbody>
      </table>

      <h3>공짜 포인트</h3>
      <table className="table">
        <tbody>
          {(
            [
              ["welcome", "가입 축하 포인트"],
              ["attendance", "출석 하루 포인트"],
              ["streak_every", "연속 출석 며칠마다 (오운완 이벤트 중엔 이벤트 보상표가 대신)"],
              ["streak_bonus", "연속 출석 보너스 포인트"],
              ["invite_inviter", "친구 초대: 초대한 사람 포인트"],
              ["invite_invitee", "친구 초대: 초대받은 사람 포인트"],
              ["invite_monthly_cap", "친구 초대: 한 사람이 한 달에 받는 최대 인원"],
              ["invite_days", "친구 초대: 가입 뒤 코드 넣을 수 있는 날 수"],
            ] as const
          ).map(([k, label]) => (
            <tr key={k}>
              <td>{label}</td>
              <td style={{ width: 120 }}>
                <input type="number" min={0} value={c.bonus[k]} onChange={(e) => setC({ ...c, bonus: { ...c.bonus, [k]: num(e.target.value) } })} />
              </td>
            </tr>
          ))}
        </tbody>
      </table>

      <h3>충전 상품</h3>
      <p className="muted small">
        가격은 구글 플레이 콘솔에 등록한 상품 가격과 똑같이 맞춰 주세요(앱은 구글이 알려 주는 가격을 보여 주고, 매출은 여기 가격으로 셉니다).
      </p>
      <table className="table">
        <thead>
          <tr>
            <th>상품 ID(플레이 콘솔과 같게)</th>
            <th>포인트</th>
            <th>가격(원)</th>
          </tr>
        </thead>
        <tbody>
          {c.products.map((p, i) => (
            <tr key={p.id}>
              <td className="mono">{p.id}</td>
              <td style={{ width: 110 }}>
                <input
                  type="number"
                  min={0}
                  value={p.points}
                  onChange={(e) => setC({ ...c, products: c.products.map((x, j) => (j === i ? { ...x, points: num(e.target.value) } : x)) })}
                />
              </td>
              <td style={{ width: 140 }}>
                <input
                  type="number"
                  min={0}
                  value={p.price_krw}
                  onChange={(e) => setC({ ...c, products: c.products.map((x, j) => (j === i ? { ...x, price_krw: num(e.target.value) } : x)) })}
                />
                <div className="muted small">{won(p.price_krw)}</div>
              </td>
            </tr>
          ))}
        </tbody>
      </table>

      <div className="actions">
        <button className="primary" onClick={save}>
          저장
        </button>
      </div>
    </div>
  );
}
