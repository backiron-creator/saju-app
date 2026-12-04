"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { api } from "@/lib/api";
import { AuditLog, Page, fmtTime } from "@/lib/types";

const SIZE = 50;

const ACTION_LABEL: Record<string, string> = {
  "content.create": "문장 초안 등록",
  "content.new_version": "게시 문장 수정(새 버전)",
  "content.update:draft": "문장 수정·초안으로",
  "content.update:reviewed": "문장 검수 완료",
  "content.update:published": "문장 게시",
  "notice.create": "공지 등록",
  "notice.update": "공지 수정",
  "notice.delete": "공지 삭제",
};

export default function AuditPage() {
  const [action, setAction] = useState("");
  const [page, setPage] = useState(1);
  const [data, setData] = useState<Page<AuditLog> | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    const p = new URLSearchParams({ page: String(page), size: String(SIZE) });
    if (action) p.set("action", action);
    api<Page<AuditLog>>(`/admin/audit-logs?${p}`)
      .then((r) => { setData(r); setError(""); })
      .catch((e) => setError((e as Error).message));
  }, [action, page]);

  const pages = data ? Math.max(1, Math.ceil(data.total / SIZE)) : 1;

  return (
    <div>
      <h1>작업 기록</h1>
      <p className="muted small">운영자가 문장·공지를 바꾼 기록입니다. 지우거나 고칠 수 없어요.</p>
      <div className="filters">
        <select value={action} onChange={(e) => { setPage(1); setAction(e.target.value); }}>
          <option value="">모든 작업</option>
          <option value="content">운세 문장 전체</option>
          <option value="content.update:published">문장 게시</option>
          <option value="content.update:reviewed">문장 검수 완료</option>
          <option value="notice">공지 전체</option>
        </select>
      </div>
      {error && <p className="error">{error}</p>}
      <table className="table">
        <thead>
          <tr>
            <th>시각</th>
            <th>운영자</th>
            <th>작업</th>
            <th>대상</th>
          </tr>
        </thead>
        <tbody>
          {data?.items.map((a) => (
            <tr key={a.id}>
              <td className="small nowrap">{fmtTime(a.created_at)}</td>
              <td>{a.admin_email ?? <span className="muted">(지워진 계정)</span>}</td>
              <td>{ACTION_LABEL[a.action] ?? a.action}</td>
              <td className="mono small">
                {a.target_type === "content" ? (
                  <Link href={`/contents?id=${a.target_id}`}>문장 #{a.target_id}</Link>
                ) : (
                  `${a.target_type === "notice" ? "공지" : a.target_type} #${a.target_id}`
                )}
              </td>
            </tr>
          ))}
          {data && !data.items.length && (
            <tr>
              <td colSpan={4} className="muted center-text">기록이 없어요.</td>
            </tr>
          )}
        </tbody>
      </table>
      <div className="pager">
        <button disabled={page <= 1} onClick={() => setPage(page - 1)}>이전</button>
        <span>{page} / {pages} 쪽 · 모두 {data?.total ?? 0}건</span>
        <button disabled={page >= pages} onClick={() => setPage(page + 1)}>다음</button>
      </div>
    </div>
  );
}
