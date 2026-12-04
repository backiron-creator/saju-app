"""기준 케이스 200건 검사 (tests/golden/cases.csv).

1. 엔진 결과가 표에 기록된 engine_* 값과 같은지 (계산이 모르게 바뀌지 않았는지)
2. 사람이 채운 기준값(ref_a / ref_b)과 같은지. status 가 '차이승인' 이면 건너뜀
3. 독립 구현(lunar_python) 대조 결과에 불일치가 없는지

규칙을 일부러 바꿨다면 `python tools/build_golden.py` 로 engine_* 를 다시 채우고,
바뀐 줄을 PR 에서 확인한다.
"""

import csv
import sys
from collections import Counter
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from build_golden import daeun_text, pillars_text, to_input  # noqa: E402

from saju_engine import calculate  # noqa: E402

CASES = list(csv.DictReader((ROOT / "tests" / "golden" / "cases.csv").open(encoding="utf-8")))


def test_case_counts():
    assert len(CASES) == 200
    assert len({c["id"] for c in CASES}) == 200
    cats = Counter(c["category"] for c in CASES)
    assert sum(v for k, v in cats.items() if k != "일반") >= 60


@pytest.mark.parametrize("c", CASES, ids=[c["id"] for c in CASES])
def test_engine_matches_snapshot(c):
    r = calculate(to_input(c))
    assert pillars_text(r) == c["engine_pillars"]
    assert daeun_text(r) == c["engine_daeun"]


def _norm(s: str) -> str:
    return " ".join(s.split())


@pytest.mark.parametrize("c", CASES, ids=[c["id"] for c in CASES])
def test_reference_values(c):
    if c["status"] == "차이승인":
        pytest.skip(c["diff_reason"] or "차이 승인됨")
    filled = False
    for ref in ("ref_a", "ref_b"):
        if c[f"{ref}_pillars"]:
            filled = True
            assert _norm(c[f"{ref}_pillars"]) == c["engine_pillars"], f"{ref} ({c[f'{ref}_source']})"
        if c[f"{ref}_daeun"]:
            filled = True
            assert _norm(c[f"{ref}_daeun"]) == c["engine_daeun"], f"{ref} 대운 ({c[f'{ref}_source']})"
    if not filled:
        pytest.skip("기준값 아직 없음")


def test_independent_cross_check_has_no_mismatch():
    bad = [c["id"] for c in CASES if c["lp_check"].startswith("불일치")]
    assert not bad
