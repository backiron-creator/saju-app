"""꿈해몽 원고(분류별 .txt, words.txt) → dream_drafts.csv, rules/dream_words.json"""
import csv
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
CATS = ["동물", "사람", "자연", "물건", "행동", "장소"]

rows = []
for cat in CATS:
    kw, lines = None, []
    for line in (HERE / f"{cat}.txt").read_text(encoding="utf-8").splitlines() + ["@"]:
        if line.startswith("@"):
            if kw:
                rows.append({"category": "dream", "key": f"dream:{cat}:{kw}", "body": "\n".join(lines).strip()})
            kw, lines = line[1:].strip(), []
        else:
            lines.append(line.rstrip())

keywords = {r["key"].split(":", 2)[2] for r in rows}
words = {}
for line in (HERE / "words.txt").read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    kw, rest = line.split(":", 1)
    also, related = rest.split("|")
    kw = kw.strip()
    assert kw in keywords, f"words.txt 의 {kw} 항목이 원고에 없어요"
    rel = [r.strip() for r in related.split(",") if r.strip()]
    for r in rel:
        assert r in keywords, f"{kw} 의 함께 보기 {r} 가 원고에 없어요"
    words[kw] = {"also": [a.strip() for a in also.split(",") if a.strip()], "related": rel}

with open(HERE.parent / "dream_drafts.csv", "w", encoding="utf-8", newline="") as f:
    w = csv.DictWriter(f, ["category", "key", "body"])
    w.writeheader()
    w.writerows(rows)
(HERE.parents[1] / "app" / "rules" / "dream_words.json").write_text(
    json.dumps(words, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
print(f"풀이 {len(rows)}개, 검색 사전 {len(words)}개")
