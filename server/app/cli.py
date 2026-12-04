"""운영 도구.

    python -m app.cli make-admin user@example.com     # 가입한 계정을 운영자로
    python -m app.cli import-contents contents.csv    # category,key,body CSV 를 초안으로 넣기
"""

from __future__ import annotations

import csv
import sys

from sqlalchemy import select

from .db import get_db
from .models import Content, User


def make_admin(email: str) -> int:
    db = next(get_db())
    user = db.scalar(select(User).where(User.email == email.lower()))
    if user is None:
        print("그 이메일로 가입한 계정이 없어요.", file=sys.stderr)
        return 1
    user.role = "admin"
    db.commit()
    print(f"{email} → admin")
    return 0


def import_contents(path: str) -> int:
    db = next(get_db())
    added = skipped = 0
    with open(path, encoding="utf-8-sig") as f:
        for r in csv.DictReader(f):
            exists = db.scalar(select(Content.id).where(Content.category == r["category"], Content.key == r["key"]))
            if exists:
                skipped += 1
                continue
            db.add(Content(category=r["category"], key=r["key"], body=r["body"], status="draft", version=1))
            added += 1
    db.commit()
    print(f"추가 {added}건, 이미 있어 건너뜀 {skipped}건 (모두 draft — 검수 후 published 로)")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) == 2 and argv[0] == "make-admin":
        return make_admin(argv[1])
    if len(argv) == 2 and argv[0] == "import-contents":
        return import_contents(argv[1])
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
