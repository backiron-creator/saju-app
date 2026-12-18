"""운세 문장 초안(content/fortune_drafts.csv) 검사: 현황표 칸을 다 채우는지, 초안으로만 들어가는지."""

import csv
from pathlib import Path

from sqlalchemy import func, select
from sqlalchemy.orm import sessionmaker

from app import cli
from app.models import Content
from app.services.fortune import CONTENT_CATEGORY, GRADE_KO, weights

CSV = Path(__file__).resolve().parents[1] / "content" / "fortune_drafts.csv"
NEWYEAR_CSV = CSV.with_name("newyear_drafts.csv")  # 신년운세: 한 해 주제·분야·달별
TARGET = 3  # 운영자 웹 현황표의 칸당 목표 변형 수
# 단정하거나 겁주는 말, 의료·투자 조언으로 읽힐 말은 쓰지 않는다
BANNED = ("반드시", "틀림없", "확실히", "무조건", "대박", "망하", "사고가 난", "병에 걸", "진단", "처방",
          "주식", "코인", "투자하세요", "소송")


def rows(path=CSV):
    with open(path, encoding="utf-8") as f:
        return list(csv.DictReader(f))


def test_csv_fills_every_cell():
    # 학업(2026-12-18 추가)은 day_report_drafts.csv 에 있다
    fields = [f for f in weights()["fields"].values() if f != "학업"]
    grades = list(GRADE_KO.values())
    expected = {f"daily:{tg}:{f}:{g}:{i}" for tg in weights()["ten_god"] for f in fields for g in grades
                for i in range(1, TARGET + 1)}
    expected |= {f"weekly:{f}:{g}:{i}" for f in fields for g in grades for i in range(1, TARGET + 1)}
    keys = [r["key"] for r in rows()]
    assert len(keys) == len(set(keys)) == len(expected) == 495
    assert set(keys) == expected
    assert {r["category"] for r in rows()} == {CONTENT_CATEGORY}


def test_wording_rules():
    bodies = [r["body"] for r in rows()]
    assert len(set(bodies)) == len(bodies), "같은 문장이 두 번 들어감"
    for r in rows():
        b = r["body"]
        assert 50 <= len(b) <= 400, r["key"]  # 2026-12-10: 짧고 직설적이라는 의견으로 3~5문장
        assert not any(w in b for w in BANNED), r["key"]
        # daily 문장은 월간·연간에도 빌려 쓰므로 특정 기간을 가리키는 말을 피한다
        if r["key"].startswith("daily:"):
            assert not any(w in b for w in ("오늘", "이번 주", "이번 달", "올해")), r["key"]


def test_import_as_draft_and_idempotent(engine, monkeypatch, capsys):
    Session = sessionmaker(engine, expire_on_commit=False)
    monkeypatch.setattr(cli, "get_db", lambda: iter([Session()]))
    assert cli.import_contents(str(CSV)) == 0
    with Session() as s:
        assert s.scalar(select(func.count()).select_from(Content)) == 495
        assert set(s.scalars(select(Content.status).distinct())) == {"draft"}
    monkeypatch.setattr(cli, "get_db", lambda: iter([Session()]))
    assert cli.import_contents(str(CSV)) == 0
    assert "건너뜀 495건" in capsys.readouterr().out
    with Session() as s:
        assert s.scalar(select(func.count()).select_from(Content)) == 495


def test_import_update_adds_new_version(engine, monkeypatch, capsys, tmp_path):
    Session = sessionmaker(engine, expire_on_commit=False)
    p = tmp_path / "c.csv"
    p.write_text("category,key,body\nfortune,k:1,예전 글\nfortune,k:2,그대로\n", encoding="utf-8")
    monkeypatch.setattr(cli, "get_db", lambda: iter([Session()]))
    assert cli.import_contents(str(p)) == 0
    with Session() as s:
        s.query(Content).update({"status": "published"})
        s.commit()
    p.write_text("category,key,body\nfortune,k:1,새 글\nfortune,k:2,그대로\nfortune,k:3,더한 글\n", encoding="utf-8")
    monkeypatch.setattr(cli, "get_db", lambda: iter([Session()]))
    assert cli.main(["import-contents", str(p), "--update"]) == 0
    assert "추가 1건, 새 버전 1건, 건너뜀 1건" in capsys.readouterr().out
    with Session() as s:
        k1 = {(c.version, c.status, c.body) for c in s.scalars(select(Content).where(Content.key == "k:1"))}
        assert k1 == {(1, "published", "예전 글"), (2, "draft", "새 글")}


def test_newyear_csv_fills_every_cell():
    tgs = list(weights()["ten_god"])
    fields = [f for f in weights()["fields"].values() if f != "학업"]  # 학업은 daily 문장을 빌려 씀
    grades = list(GRADE_KO.values())
    expected = {f"yearly_theme:{tg}:1" for tg in tgs}
    expected |= {f"yearly:{tg}:{f}:{g}:1" for tg in tgs for f in fields for g in grades}
    expected |= {f"yearly_month:{tg}:{g}:1" for tg in tgs for g in grades}
    r = rows(NEWYEAR_CSV)
    keys = [x["key"] for x in r]
    assert len(keys) == len(set(keys)) == 190 and set(keys) == expected
    bodies = [x["body"] for x in r] + [x["body"] for x in rows()]
    assert len(set(bodies)) == len(bodies), "같은 문장이 두 번 들어감"
    for x in r:
        assert x["category"] == CONTENT_CATEGORY
        assert 60 <= len(x["body"]) <= 400 and not any(w in x["body"] for w in BANNED), x["key"]


DAY_REPORT_CSV = CSV.with_name("day_report_drafts.csv")  # 오늘의 운세 보고서(2026-12-18)


def test_day_report_csv_covers_keys():
    tgs, grades = list(weights()["ten_god"]), list(GRADE_KO.values())
    expected = {f"daily_line:{tg}:{g}:{i}" for tg in tgs for g in grades for i in (1, 2, 3)}
    expected |= {f"daily_act:{tg}:{k}:{i}" for tg in tgs for k in ("push", "rest", "avoid") for i in (1, 2, 3)}
    expected |= {f"daily_time:{tg}:{g}:{i}" for tg in tgs for g in grades for i in (1, 2)}
    expected |= {f"daily:{tg}:학업:{g}:{i}" for tg in tgs for g in grades for i in (1, 2, 3)}
    expected |= {f"weekly:학업:{g}:{i}" for g in grades for i in (1, 2, 3)}
    rs = rows(DAY_REPORT_CSV)
    keys = [r["key"] for r in rs]
    assert len(keys) == len(set(keys)) == len(expected) == 339
    assert set(keys) == expected
    assert len({r["body"] for r in rs}) == len(rs), "같은 문장이 두 번 들어감"
    for r in rs:
        b = r["body"]
        assert not any(w in b for w in BANNED), r["key"]
        if r["key"].startswith("daily:"):
            assert 100 <= len(b) <= 400, r["key"]
            assert not any(w in b for w in ("오늘", "이번 주", "이번 달", "올해")), r["key"]
