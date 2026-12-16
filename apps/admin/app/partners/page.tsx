"use client";

import { useEffect, useState } from "react";
import { api } from "@/lib/api";

type Link = { name: string; label: string; url: string; sponsored: boolean };
type Settings = { enabled: boolean; links: Record<string, Link> };
type PartnersAdmin = { settings: Settings; defaults: Record<string, Link>; placeholders: string[] };

const ORDER = ["food", "stay", "tour", "flight", "exercise", "book", "movie", "shop"];
const EXAMPLE: Record<string, string> = {
  food: "근처 치킨 맛집",
  stay: "속초 숙소",
  tour: "속초 가볼만한곳",
  flight: "후쿠오카 항공권 (도시 코드 FUK)",
  exercise: "초보 요가",
  book: "위로가 되는 에세이 추천",
  movie: "웃긴 코미디 영화 추천",
  shop: "초록 나무 젓가락 (오늘의 행운 색 + 행운템)",
};

/** 오늘의 쉼표(오늘의 운세 맨 아래 맛집·여행·운동·독서·영화 추천)와 오늘의 행운템(쇼핑)의 버튼 주소. 제휴가 끝나면 여기서 주소만 바꾼다. */
export default function PartnersPage() {
  const [d, setD] = useState<PartnersAdmin | null>(null);
  const [c, setC] = useState<Settings | null>(null);
  const [error, setError] = useState("");
  const [msg, setMsg] = useState("");

  useEffect(() => {
    api<PartnersAdmin>("/admin/partners")
      .then((r) => {
        setD(r);
        setC(r.settings);
      })
      .catch((e) => setError((e as Error).message));
  }, []);

  if (error && !c) return <p className="error">{error}</p>;
  if (!d || !c) return <p className="muted">불러오는 중…</p>;

  const set = (k: string, patch: Partial<Link>) => setC({ ...c, links: { ...c.links, [k]: { ...c.links[k], ...patch } } });

  async function save() {
    if (!c) return;
    setError("");
    setMsg("");
    try {
      const links = Object.fromEntries(
        ORDER.map((k) => [k, { url: c.links[k].url, label: c.links[k].label, sponsored: c.links[k].sponsored }]),
      );
      const r = await api<PartnersAdmin>("/admin/partners", { method: "PUT", json: { enabled: c.enabled, links } });
      setD(r);
      setC(r.settings);
      setMsg("저장했어요. 앱에서 오늘의 운세를 다시 열면 새 주소로 바뀌어요.");
    } catch (e) {
      setError((e as Error).message);
    }
  }

  return (
    <div style={{ maxWidth: 900 }}>
      <div className="head">
        <h1>추천·제휴 링크</h1>
      </div>
      <p className="muted small">
        앱의 오늘의 운세 맨 아래 &lsquo;오늘의 쉼표&rsquo;는 오늘 기분에 맞춰 맛집·여행·항공권·운동·독서·영화를 하나씩 추천하고, 버튼을 누르면 아래
        주소로 열어요. 제휴 전에는 네이버 검색으로 열리고, 제휴 사이트에 가입한 뒤 그 사이트가 준 주소를 넣으면 앱 수정 없이 바로 바뀌어요.
      </p>
      <p className="muted small">
        주소 안에 <code>{"{q}"}</code>(검색어), <code>{"{place}"}</code>(장소·메뉴 이름), <code>{"{iata}"}</code>(항공권 도시 코드)를 넣으면 그
        자리에 추천 값이 들어가요. 주소를 비우고 저장하면 기본값(네이버 검색)으로 돌아가요. 제휴 링크는 &lsquo;제휴&rsquo;에 체크해 주세요. 앱 버튼에
        &lsquo;제휴&rsquo; 표시와 수수료 안내가 붙어요(추천·보증 표시 의무).
      </p>
      {error && <p className="error">{error}</p>}
      {msg && <p className="ok">{msg}</p>}

      <label style={{ display: "block", margin: "10px 0" }}>
        <input type="checkbox" checked={c.enabled} onChange={(e) => setC({ ...c, enabled: e.target.checked })} style={{ width: "auto", marginRight: 6 }} />
        앱에 오늘의 쉼표 보이기
      </label>

      <table className="table">
        <thead>
          <tr>
            <th style={{ width: 80 }}>분야</th>
            <th style={{ width: 150 }}>버튼 글자</th>
            <th>주소</th>
            <th style={{ width: 60 }}>제휴</th>
          </tr>
        </thead>
        <tbody>
          {ORDER.map((k) => {
            const l = c.links[k];
            const isDefault = l.url === d.defaults[k].url;
            return (
              <tr key={k}>
                <td>{l.name}</td>
                <td>
                  <input value={l.label} maxLength={20} onChange={(e) => set(k, { label: e.target.value })} />
                </td>
                <td>
                  <input className="mono" value={l.url} maxLength={500} onChange={(e) => set(k, { url: e.target.value })} />
                  <div className="muted small">
                    {isDefault ? "기본값(네이버 검색)" : "바꾼 주소"} · 예: {EXAMPLE[k]}
                  </div>
                </td>
                <td style={{ textAlign: "center" }}>
                  <input type="checkbox" checked={l.sponsored} onChange={(e) => set(k, { sponsored: e.target.checked })} style={{ width: "auto" }} />
                </td>
              </tr>
            );
          })}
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
