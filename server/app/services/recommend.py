"""오늘의 쉼표: 오늘의 운세에 맞춘 맛집·여행·항공권·운동·독서·영화 추천.

1. 오늘의 기분(mood) = 오늘 일진 십성(rules/recommend.json mood_by_ten_god). 다만 총운이 낮으면 '가라앉는 날',
   원국과 충·형이 있고 총운이 아주 좋지 않으면 '지치는 날'을 먼저 쓴다.
2. 분야별로 그 기분 목록에서 hash(프로필+날짜+분야)로 하나 고른다 → 하루 동안 같은 추천.
   음식은 '오늘의 행운' 오행과 같은 메뉴를, 여행지는 행운 방향에서 기분에 맞는 곳을 먼저 고른다.
3. 링크는 분야별 주소 틀(partners)에 검색어를 넣어 만든다. 제휴 전엔 네이버 검색, 제휴 뒤엔 운영자 웹에서
   주소만 바꾸면 앱 수정 없이 바뀐다. 제휴 링크(sponsored)가 하나라도 있으면 '제휴 링크' 안내를 붙인다.
"""

from __future__ import annotations

import copy
import hashlib
import json
import re
from functools import lru_cache
from pathlib import Path
from urllib.parse import quote

from sqlalchemy.orm import Session

from ..core.errors import AppError
from ..models import AppSetting, User

RULES = Path(__file__).resolve().parent.parent / "rules" / "recommend.json"
SETTING_KEY = "partners"
KINDS = ("food", "stay", "tour", "flight", "exercise", "book", "movie", "shop")
PLACEHOLDERS = {"q", "place", "iata"}


@lru_cache
def rules() -> dict:
    return json.loads(RULES.read_text(encoding="utf-8"))


# ---------- 링크 설정(운영자 웹) ----------

def partners(db: Session) -> dict:
    """{"enabled": bool, "links": {kind: {name, label, url, sponsored}}}. 운영자가 바꾼 값이 기본값을 이긴다."""
    out = {"enabled": True, "links": copy.deepcopy(rules()["partners"])}
    row = db.get(AppSetting, SETTING_KEY)
    if row:
        v = row.value or {}
        if "enabled" in v:
            out["enabled"] = bool(v["enabled"])
        for k, link in (v.get("links") or {}).items():
            if k in out["links"] and isinstance(link, dict):
                out["links"][k].update({f: link[f] for f in ("label", "url", "sponsored") if f in link})
    return out


def _check_url(url: str, name: str) -> str:
    url = (url or "").strip()
    if not url.startswith("https://") or len(url) > 500 or any(c in url for c in ' "<>'):
        raise AppError(422, "BAD_URL", f"{name} 주소는 https:// 로 시작하는 500자 이하 주소여야 해요.")
    unknown = set(re.findall(r"\{(\w*)\}", url)) - PLACEHOLDERS
    if unknown:
        raise AppError(422, "BAD_PLACEHOLDER",
                       f"{name} 주소에 모르는 칸이 있어요: {', '.join('{' + u + '}' for u in sorted(unknown))}. "
                       "쓸 수 있는 칸은 {q} {place} {iata} 예요.")
    return url


def save_partners(db: Session, admin: User, body: dict) -> dict:
    """보낸 칸만 바꾼다. 예: {"links": {"flight": {"url": "https://.../{iata}", "sponsored": true}}}.
    주소를 빈 값으로 보내면 기본값(네이버 검색)으로 돌아간다."""
    cur = dict(row.value) if (row := db.get(AppSetting, SETTING_KEY)) else {}
    if "enabled" in body:
        cur["enabled"] = bool(body["enabled"])
    links = dict(cur.get("links") or {})
    for k, link in (body.get("links") or {}).items():
        if k not in KINDS or not isinstance(link, dict):
            raise AppError(422, "BAD_KIND", f"모르는 분야예요: {k}")
        name = rules()["partners"][k]["name"]
        o = dict(links.get(k) or {})
        if "url" in link:
            if (link["url"] or "").strip():
                o["url"] = _check_url(link["url"], name)
            else:
                o.pop("url", None)
        if "label" in link:
            label = str(link["label"] or "").strip()
            if len(label) > 20:
                raise AppError(422, "BAD_LABEL", f"{name} 버튼 글자는 20자까지예요.")
            if label:
                o["label"] = label
            else:
                o.pop("label", None)
        if "sponsored" in link:
            o["sponsored"] = bool(link["sponsored"])
        links[k] = o
    cur["links"] = links
    if row is None:
        db.add(AppSetting(key=SETTING_KEY, value=cur, updated_by=admin.id))
    else:
        row.value, row.updated_by = cur, admin.id
    db.flush()
    return partners(db)


def _link(cfg: dict, kind: str, q: str, place: str, iata: str = "") -> dict:
    p = cfg["links"][kind]
    url = (p["url"].replace("{q}", quote(q)).replace("{place}", quote(place)).replace("{iata}", quote(iata)))
    return {"kind": kind, "label": p["label"], "url": url, "sponsored": bool(p["sponsored"])}


# ---------- 오늘의 행운템 쇼핑 링크 ----------

# 행운 물건 중 살 수 없는 것(산책 등)은 색 소품만 찾는다
NOT_FOR_SALE = {"햇빛 산책", "흙 냄새 나는 산책길", "어항 사진", "따뜻한 차"}


def lucky_shop(db: Session, lucky: dict) -> list[dict]:
    """오늘의 행운 색·물건을 바로 찾아보는 쇼핑 링크(분야 shop). 운영자가 추천을 꺼 두었으면 빈 목록."""
    cfg = partners(db)
    if not cfg["enabled"]:
        return []
    color, item = lucky["color"], lucky["item"]
    out = []
    if item not in NOT_FOR_SALE:
        out.append(_link(cfg, "shop", f"{color} {item}", item) | {"label": f"{item} 찾기"})
    out.append(_link(cfg, "shop", f"{color} 컬러 소품", color) | {"label": f"{color} 소품 보기"})
    return out


# ---------- 추천 ----------

def _h(seed: str, part: str) -> int:
    return int.from_bytes(hashlib.sha256(f"{seed}|rest|{part}".encode()).digest()[:4], "big")


def _choose(seq: list, seed: str, part: str):
    return seq[_h(seed, part) % len(seq)]


def mood_of(f: dict) -> str:
    """오늘의 운세 계산 결과(fortune.compute)로 오늘의 기분."""
    r = rules()
    total = f["scores"]["total"]
    if total < r["low_total"]:
        return "blue"
    if total < r["clash_total"] and any(i["relation"] in ("충", "형") for i in f.get("interactions") or []):
        return "tired"
    return r["mood_by_ten_god"][f["ten_god"]]


def compute(db: Session, f: dict, lucky: dict, seed: str) -> dict | None:
    """오늘의 운세 하나에 붙일 추천. 운영자가 꺼 두었으면 None."""
    cfg = partners(db)
    if not cfg["enabled"]:
        return None
    r = rules()
    mood = mood_of(f)
    m = r["moods"][mood]
    rest = mood in ("blue", "tired") or f["scores"]["health"] < r["rest_health"]
    seed = f"{seed}|{f['period_key']}"

    foods = [x for x in m["food"] if x["el"] == lucky["element"]] or m["food"]
    food = _choose(foods, seed, "food")
    food_why = food["why"]
    if food["el"] == lucky["element"]:
        food_why += f" 오늘 채우면 좋은 {lucky['element_ko']} 기운과도 잘 맞아요."

    direction = lucky["direction"][:2]  # 동쪽·남쪽·서쪽·북쪽·가운(데)
    places = r["trips"][direction]
    fit = [p for p in places if set(p["tags"]) & set(m["trip_tags"])] or places
    trip = _choose(fit, seed, "trip")
    where = "가까운 곳" if direction == "가운" else direction
    flight = _choose(r["flights"][direction], seed, "flight")
    ex, book, movie = (_choose(m[k], seed, k) for k in ("exercise", "book", "movie"))

    items = [
        {"kind": "food", "title": "맛집", "pick": food["name"], "why": food_why,
         "links": [_link(cfg, "food", f"근처 {food['name']} 맛집", food["name"])]},
        {"kind": "trip", "title": "여행", "pick": f"{trip['place']} · {trip['note']}",
         "why": f"오늘 행운의 방향이 {where}이에요. {m['trip_why']}",
         "links": [_link(cfg, "tour", f"{trip['place']} 가볼만한곳", trip["place"]),
                   _link(cfg, "stay", f"{trip['place']} 숙소", trip["place"])]},
        {"kind": "flight", "title": "멀리 떠난다면", "pick": flight["place"],
         "why": f"{where}으로 가까운 곳이라 오늘의 방향과 맞아요. 날짜만 미리 살펴봐도 기분이 설레요."
         if direction != "가운" else "멀리 가기보다 가까운 섬으로 훌쩍 떠나 보는 것도 좋아요.",
         "links": [_link(cfg, "flight", f"{flight['place']} 항공권", flight["place"], flight["iata"])]},
        {"kind": "exercise", "title": "운동", "pick": ex["name"], "why": ex["why"],
         "links": [_link(cfg, "exercise", ex["q"], ex["name"])]},
        {"kind": "book", "title": "독서", "pick": book["name"], "why": book["why"],
         "links": [_link(cfg, "book", book["q"], book["name"])]},
        {"kind": "movie", "title": "영화", "pick": movie["name"], "why": movie["why"],
         "links": [_link(cfg, "movie", movie["q"], movie["name"])]},
    ]
    sponsored = any(link["sponsored"] for it in items for link in it["links"])
    return {
        "mood": mood,
        "title": "오늘은 쉬어 가기 좋은 날" if rest else m["title"],
        "mood_title": m["title"],
        "rest": rest,
        "headline": m["headline"],
        "items": items,
        "sponsored_note": r["sponsored_note"] if sponsored else None,
    }
