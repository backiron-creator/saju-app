from saju_engine.constants import BRANCHES
from saju_engine.relations import CLASH, DESTRUCTION, HARM, SIX_HARMONY, relations


def b(ch):
    return BRANCHES.index(ch)


def test_table_sizes():
    assert len(SIX_HARMONY) == len(CLASH) == len(DESTRUCTION) == len(HARM) == 6
    # 육합은 모든 지지를 한 번씩 짝지음
    assert sorted(x for p in SIX_HARMONY for x in p) == list(range(12))


def test_known_pairs():
    assert relations(b("자"), b("오")) == ["충"]
    assert relations(b("자"), b("축")) == ["육합"]
    assert relations(b("사"), b("신")) == ["육합", "형", "파"]
    assert relations(b("인"), b("해")) == ["육합", "파"]
    assert relations(b("자"), b("묘")) == ["형"]
    assert relations(b("오"), b("오")) == ["형"]  # 자형
    assert relations(b("자"), b("자")) == []
    assert relations(b("자"), b("미")) == ["해"]
    assert relations(b("인"), b("사")) == ["형", "해"]


def test_symmetric():
    for x in range(12):
        for y in range(12):
            assert relations(x, y) == relations(y, x)
