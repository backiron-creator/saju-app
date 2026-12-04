"""운세 문장 초안(content/fortune_drafts.csv) 검사: 현황표 칸을 다 채우는지, 초안으로만 들어가는지."""

import csv
from pathlib import Path

from sqlalchemy import func, select
from sqlalchemy.orm import sessionmaker

from app import cli
from app.models import Content
from app.services.fortune import CONTENT_CATEGORY, GRADE_KO, weights

CSV = Path(__file__).resolve().parents[1] / "content" / "fortune_drafts.csv"
TARGET = 3  # 운영자 웹 현황표의 칸당 목표 변형 수
# 단정하거나 겁주는 말, 의료·투자 조언으로 읽힐 말은 쓰지 않는다
BANNED = ("반드시", "틀림없", "확실히", "무조건", "대박", "망하", "사고가 난", "병에 걸", "진단", "처방",
          "주식", "코인", "투자하세요", "소송")


def rows():
    with open(CSV, encoding="utf-8") as f:
        return list(csv.DictReader(f))


def test_csv_fills_every_cell():
    fields = list(weights()["fields"].values())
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
        assert 10 <= len(b) <= 120, r["key"]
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
