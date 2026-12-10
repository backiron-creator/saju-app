"""약관·개인정보 처리방침 등 법적 문서.

본문은 app/legal/*.md 에 있고, {{company}} 같은 빈칸은 운영자 웹 > 사업자 정보(app_settings 'business')에서
채운다. 비어 있는 칸은 "(준비 중)"으로 보인다. 앱(GET /api/v1/legal/{kind})과
누리집(GET /legal/{kind}, 플레이 스토어에 적는 주소)이 같은 본문을 쓴다.
"""

from __future__ import annotations

import html
import re
from functools import lru_cache
from pathlib import Path

from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..core.errors import AppError
from ..models import AppSetting, User

LEGAL_DIR = Path(__file__).resolve().parent.parent / "legal"

# kind → (제목, 버전 설정 이름 또는 None)
DOCS: dict[str, tuple[str, str | None]] = {
    "terms": ("이용약관", "terms_version"),
    "privacy": ("개인정보 처리방침", "privacy_version"),
    "refund": ("유료 서비스·환불 정책", "terms_version"),
    "ai_transfer": ("개인정보 국외 이전 안내", "ai_transfer_version"),
    "marketing": ("마케팅 정보 받기", "marketing_version"),
    "fortune_notice": ("운세 이용 안내", None),
    "delete_account": ("계정과 데이터 삭제", None),
    "business": ("사업자 정보", None),
}

# 운영자 웹에서 채우는 칸. (이름, 설명)
FIELDS: dict[str, str] = {
    "app_name": "앱 이름",
    "company": "상호(회사 이름)",
    "ceo": "대표자",
    "biz_no": "사업자등록번호",
    "mail_order_no": "통신판매업 신고번호",
    "address": "사업장 주소",
    "phone": "고객센터 전화",
    "email": "고객센터 이메일",
    "privacy_officer": "개인정보 보호책임자(이름·직책)",
    "effective_date": "약관 시행일(예: 2027년 1월 1일)",
}
DEFAULTS = {"app_name": "갓생사주"}  # 2026-12-10 chule 결정. 운영자 웹에서 바꿀 수 있다
BLANK = "(준비 중)"
# 앱 이름이 비어 있으면 문장이 어색하지 않게 이렇게 쓴다(예: "이 앱 이용약관")
UNNAMED_APP = "이 앱"


@lru_cache
def _template(kind: str) -> str:
    return (LEGAL_DIR / f"{kind}.md").read_text(encoding="utf-8")


def business(db: Session) -> dict[str, str]:
    row = db.get(AppSetting, "business")
    saved = row.value if row else {}
    return {k: str(saved.get(k) or DEFAULTS.get(k, "")).strip() for k in FIELDS}


def save_business(db: Session, admin: User, body: dict) -> dict[str, str]:
    cur = business(db)
    for k, v in body.items():
        if k not in FIELDS:
            raise AppError(422, "UNKNOWN_FIELD", f"없는 칸이에요: {k}")
        if not isinstance(v, str) or len(v) > 200:
            raise AppError(422, "BAD_VALUE", f"{FIELDS[k]}은 200자 안의 글자여야 해요.")
        cur[k] = v.strip()
    row = db.get(AppSetting, "business")
    if row is None:
        db.add(AppSetting(key="business", value=cur, updated_by=admin.id))
    else:
        row.value, row.updated_by = cur, admin.id
    db.flush()
    return business(db)


def document(db: Session, kind: str) -> dict:
    if kind not in DOCS:
        raise AppError(404, "LEGAL_NOT_FOUND", "없는 문서예요.")
    title, version_key = DOCS[kind]
    info = business(db)
    info["app_name"] = info["app_name"] or UNNAMED_APP
    body = re.sub(r"\{\{(\w+)\}\}", lambda m: info.get(m.group(1)) or BLANK, _template(kind))
    version = getattr(get_settings(), version_key) if version_key else None
    return {"kind": kind, "title": title, "version": version, "body": body}


def missing_fields(db: Session) -> list[str]:
    info = business(db)
    return [label for k, label in FIELDS.items() if not info[k]]


# ---------- 누리집용 HTML ----------

def _inline(text: str) -> str:
    t = html.escape(text)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    return re.sub(r"(https?://[^\s<,)]+)", r'<a href="\1">\1</a>', t)


def to_html(md: str) -> str:
    """이 폴더의 문서에 쓰는 만큼만: #·##·### 제목, - 목록, 1. 목록, | 표, 빈 줄로 나눈 문단."""
    out: list[str] = []
    lines = md.splitlines()
    i = 0
    while i < len(lines):
        line = lines[i].rstrip()
        s = line.strip()
        if not s:
            i += 1
            continue
        if m := re.match(r"(#{1,3}) (.*)", s):
            n = len(m.group(1))
            out.append(f"<h{n}>{_inline(m.group(2))}</h{n}>")
            i += 1
        elif s.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                if not all(re.fullmatch(r"-+", c) for c in cells):
                    rows.append(cells)
                i += 1
            head, *body = rows
            out.append("<table><thead><tr>" + "".join(f"<th>{_inline(c)}</th>" for c in head) + "</tr></thead><tbody>"
                       + "".join("<tr>" + "".join(f"<td>{_inline(c)}</td>" for c in r) + "</tr>" for r in body)
                       + "</tbody></table>")
        elif re.match(r"(- |\d+\. )", s):
            tag = "ul" if s.startswith("- ") else "ol"
            items: list[str] = []
            while i < len(lines) and (st := lines[i].strip()) and (re.match(r"(- |\d+\. )", st) or lines[i].startswith("   ")):
                if lines[i].startswith("   ") and items:  # 들여쓴 줄은 앞 항목의 하위 목록
                    items[-1] += "<br>· " + _inline(re.sub(r"^(- |\d+\. )", "", st))
                else:
                    items.append(_inline(re.sub(r"^(- |\d+\. )", "", st)))
                i += 1
            out.append(f"<{tag}>" + "".join(f"<li>{x}</li>" for x in items) + f"</{tag}>")
        else:
            para = []
            while i < len(lines) and (st := lines[i].strip()) and not re.match(r"(#{1,3} |- |\d+\. |\|)", st):
                para.append(_inline(st))
                i += 1
            out.append("<p>" + "<br>".join(para) + "</p>")
    return "\n".join(out)


PAGE = """<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} - {app}</title>
<style>
body{{font-family:-apple-system,"Apple SD Gothic Neo","Malgun Gothic","Noto Sans KR",sans-serif;color:#2d2640;
background:#faf8ff;margin:0;line-height:1.7}}
main{{max-width:760px;margin:0 auto;padding:28px 20px 60px;background:#fff;min-height:100vh}}
h1{{font-size:1.5rem;margin:0 0 18px}} h2{{font-size:1.15rem;margin:28px 0 8px}} h3{{font-size:1rem;margin:20px 0 6px}}
table{{border-collapse:collapse;width:100%;font-size:.9rem;display:block;overflow-x:auto}}
th,td{{border:1px solid #ddd6f0;padding:6px 8px;vertical-align:top;text-align:left}} th{{background:#f3effd}}
nav{{font-size:.9rem;margin-bottom:20px}} nav a{{margin-right:12px;color:#6b4fbb}} a{{color:#6b4fbb;word-break:break-all}}
footer{{margin-top:40px;font-size:.8rem;color:#777}}
</style></head><body><main>
<nav>{nav}</nav>
{body}
{version}
<footer>{footer}</footer>
</main></body></html>"""

WEB_DOCS = ("terms", "privacy", "refund", "fortune_notice", "delete_account", "business")


def page(db: Session, kind: str) -> str:
    d = document(db, kind)
    info = business(db)
    app = html.escape(info["app_name"] or UNNAMED_APP)
    nav = "".join(f'<a href="/legal/{k.replace("_", "-")}">{DOCS[k][0]}</a>' for k in WEB_DOCS)
    version = f'<p style="color:#777;font-size:.85rem">문서 버전 {html.escape(d["version"])}</p>' if d["version"] else ""
    footer = " · ".join(html.escape(x) for x in (info["company"], info["email"]) if x)
    return PAGE.format(title=html.escape(d["title"]), app=app, nav=nav, body=to_html(d["body"]), version=version,
                       footer=footer)
