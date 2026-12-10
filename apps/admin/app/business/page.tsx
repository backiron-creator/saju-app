"use client";

import { useEffect, useState } from "react";
import { api } from "@/lib/api";

type Business = { fields: Record<string, string>; values: Record<string, string>; missing: string[] };

const DOCS = [
  ["terms", "이용약관"],
  ["privacy", "개인정보 처리방침"],
  ["refund", "유료 서비스·환불 정책"],
  ["fortune-notice", "운세 이용 안내"],
  ["delete-account", "계정 삭제 안내"],
  ["business", "사업자 정보"],
] as const;

export default function BusinessPage() {
  const [b, setB] = useState<Business | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  useEffect(() => {
    api<Business>("/admin/legal/business").then(setB).catch((e) => setError((e as Error).message));
  }, []);

  if (error && !b) return <p className="error">{error}</p>;
  if (!b) return <p className="muted">불러오는 중…</p>;

  async function save() {
    if (!b) return;
    setError("");
    setMsg("");
    try {
      setB(await api<Business>("/admin/legal/business", { method: "PUT", json: b.values }));
      setMsg("저장했어요. 앱과 약관 페이지에 바로 반영돼요.");
    } catch (e) {
      setError((e as Error).message);
    }
  }

  return (
    <div style={{ maxWidth: 720 }}>
      <div className="head">
        <h1>사업자 정보·약관</h1>
      </div>
      <p className="muted small">
        여기 넣은 값이 이용약관, 개인정보 처리방침, 환불 정책의 빈칸과 앱의 마이 &gt; 설정 &gt; 사업자 정보에 들어가요. 비워 둔 칸은
        &quot;(준비 중)&quot;으로 보여요. 통신판매업 신고 뒤에는 사업자 정보를 꼭 모두 채워 주세요(전자상거래법 표시 의무).
      </p>
      {b.missing.length > 0 && <p className="error">아직 빈칸: {b.missing.join(", ")}</p>}
      {error && <p className="error">{error}</p>}
      {msg && <p className="ok">{msg}</p>}

      <table className="table">
        <tbody>
          {Object.entries(b.fields).map(([k, label]) => (
            <tr key={k}>
              <td style={{ width: 220 }}>{label}</td>
              <td>
                <input value={b.values[k] ?? ""} maxLength={200} onChange={(e) => setB({ ...b, values: { ...b.values, [k]: e.target.value } })} />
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

      <h3>공개 주소 (플레이 콘솔에 적는 곳)</h3>
      <ul>
        {DOCS.map(([slug, label]) => (
          <li key={slug}>
            {label}:{" "}
            <a href={`/legal/${slug}`} target="_blank" rel="noreferrer" className="mono">
              {typeof window !== "undefined" ? window.location.origin : ""}/legal/{slug}
            </a>
          </li>
        ))}
      </ul>
      <p className="muted small">
        약관 문장 자체를 고치려면 개발자에게 요청해 주세요(server/app/legal 폴더). 문장을 크게 바꿀 때는 버전을 올리고 시행 7일 전(불리한 변경은
        30일 전) 공지해야 해요.
      </p>
    </div>
  );
}
