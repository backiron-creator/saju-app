"""운영 도구.

    python -m app.cli make-admin user@example.com     # 가입한 계정을 운영자로
    python -m app.cli import-contents contents.csv    # category,key,body CSV 를 초안으로 넣기
    python -m app.cli import-contents contents.csv --update  # 이미 있는 키도 글이 바뀌었으면 새 버전(초안)으로
    python -m app.cli send-morning [--dry-run]        # 지금 시각(한국)에 오전·오후 알림 시각이 된 사람에게 보내기 (매시 cron)
    python -m app.cli test-push user@example.com [afternoon]  # 그 계정의 휴대폰으로 시험 알림 한 통(기본 오전 문구)
    python -m app.cli push-status                     # 알림 키·알림 켠 계정·휴대폰·마지막 보낸 날
    python -m app.cli purge-withdrawn [--dry-run]     # 탈퇴하고 30일 지난 계정을 지우기 (매일 cron)
    python -m app.cli ai-test                         # AI 상담 키가 잘 들어갔는지 짧은 질문 하나로 확인
"""

from __future__ import annotations

import csv
import sys

from sqlalchemy import func, select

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


def import_contents(path: str, update: bool = False) -> int:
    """CSV 를 초안으로 넣는다. update 면 이미 있는 키라도 최신 버전과 글이 다르면 다음 버전 초안을 더한다
    (게시된 옛 버전은 새 버전을 게시할 때까지 그대로 앱에 나간다)."""
    db = next(get_db())
    added = updated = skipped = 0
    with open(path, encoding="utf-8-sig") as f:
        for r in csv.DictReader(f):
            latest = db.scalar(select(Content).where(Content.category == r["category"], Content.key == r["key"])
                               .order_by(Content.version.desc()).limit(1))
            if latest is None:
                db.add(Content(category=r["category"], key=r["key"], body=r["body"], status="draft", version=1))
                added += 1
            elif update and latest.body.strip() != r["body"].strip():
                db.add(Content(category=r["category"], key=r["key"], body=r["body"], status="draft",
                               version=latest.version + 1))
                updated += 1
            else:
                skipped += 1
    db.commit()
    print(f"추가 {added}건, 새 버전 {updated}건, 건너뜀 {skipped}건 (모두 draft — 검수 후 published 로)")
    return 0


def _fortune_message(db, user: User, slot: str = "morning") -> tuple[str, str] | None:
    """본인 프로필(없으면 처음 등록한 프로필)의 오늘 운세로 알림 문구를 만든다.
    제목은 빗댄 한마디, 본문은 운세 문장, 점수는 맨 아래(services/push_message.py)."""
    from .api.v1.fortunes import build
    from .models import Profile
    from .services.fortune import today_kst
    from .services.push_message import compose

    profiles = list(db.scalars(select(Profile).where(Profile.user_id == user.id).order_by(Profile.created_at)))
    if not profiles:
        return None
    p = next((x for x in profiles if x.relation == "self"), profiles[0])
    today = today_kst()
    f = build(db, p, "day", today)
    return compose(slot, p.nickname, f.sections, today, str(user.id))


def _send_to_user(db, sender, user: User, title: str, body: str) -> int:
    from .models import DeviceToken

    sent = 0
    for t in list(db.scalars(select(DeviceToken).where(DeviceToken.user_id == user.id))):
        r = sender.send(t.token, title, body, {"route": "/fortune"})
        if r.ok:
            sent += 1
        elif r.unregistered:
            db.delete(t)
        else:
            print(f"보내기 실패 ({user.id}): {r.error}", file=sys.stderr)
    return sent


SLOTS = {  # 알림 이름, 켜짐 칸, 시각 칸, 보낸 날 칸
    "morning": ("오전", "morning_push", "push_hour", "morning_sent_on"),
    "afternoon": ("오후", "afternoon_push", "afternoon_hour", "afternoon_sent_on"),
}


def send_morning(dry_run: bool = False, hour: int | None = None) -> int:
    """이름은 cron 때문에 그대로 두었지만 오전·오후 알림을 모두 보낸다."""
    from datetime import datetime, timedelta, timezone

    from .models import DeviceToken
    from .services import push
    from .services.fortune import today_kst

    sender = None if dry_run else push.sender()
    if sender is None and not dry_run:
        print(f"Firebase 키 문제로 알림을 보내지 않았어요: {push.key_problem()}", file=sys.stderr)
        return 1
    db = next(get_db())
    today = today_kst()
    if hour is None:
        hour = (datetime.now(timezone.utc) + timedelta(hours=9)).hour
    now_kst = datetime.now(timezone.utc) + timedelta(hours=9)
    for slot, (label, on_col, hour_col, sent_col) in SLOTS.items():
        on, at, sent = getattr(User, on_col), getattr(User, hour_col), getattr(User, sent_col)
        # 정각에 못 돌았어도 그날 안에는 보낸다: 설정 시각이 지났고 오늘 아직 안 보낸 사람.
        # 오전 알림을 놓친 채 오후가 되면 오전 것은 건너뛴다(한꺼번에 두 통 가지 않게).
        q = select(User).where(User.status == "active", on.is_(True), at <= hour,
                               (sent.is_(None)) | (sent < today), User.id.in_(select(DeviceToken.user_id)))
        if slot == "morning":
            q = q.where((User.afternoon_push.is_(False)) | (User.afternoon_hour > hour))
        users = list(db.scalars(q))
        people = devices = 0
        for u in users:
            msg = _fortune_message(db, u, slot)
            if msg is None:
                continue
            if dry_run:
                print(f"[dry-run] {label} {u.id}: {msg[0]} / {msg[1]!r}")
                people += 1
                continue
            n = _send_to_user(db, sender, u, *msg)
            if n:  # 한 대도 못 받았으면 다음 시간에 다시 해 본다
                setattr(u, sent_col, today)
            db.commit()
            people += 1 if n else 0
            devices += n
        print(f"{now_kst:%Y-%m-%d %H:%M} {label} 알림: 대상 {len(users)}명, 보냄 {people}명, 휴대폰 {devices}대")
    return 0


def push_status() -> int:
    """알림이 안 올 때 살펴볼 것들을 한 번에 보여 준다."""
    from datetime import datetime, timedelta, timezone
    from pathlib import Path

    from .models import DeviceToken
    from .services import push
    from .services.fortune import today_kst

    problem = push.key_problem()
    print("Firebase 키:", "정상" if problem is None else problem)
    print("지금 한국 시각:", f"{datetime.now(timezone.utc) + timedelta(hours=9):%Y-%m-%d %H:%M}", "/ 오늘:", today_kst())
    db = next(get_db())
    users = list(db.scalars(select(User).where(User.morning_push.is_(True) | User.afternoon_push.is_(True))))
    print(f"운세 알림을 켠 계정: {len(users)}명")
    for u in users:
        n = len(list(db.scalars(select(DeviceToken.id).where(DeviceToken.user_id == u.id))))
        am = f"오전 {u.push_hour}시(마지막 {u.morning_sent_on or '없음'})" if u.morning_push else "오전 끔"
        pm = f"오후 {u.afternoon_hour}시(마지막 {u.afternoon_sent_on or '없음'})" if u.afternoon_push else "오후 끔"
        print(f"  {u.email}  {am}  {pm}  휴대폰 {n}대"
              + ("  (탈퇴)" if u.status != "active" else ""))
    off = db.scalar(select(func.count()).select_from(DeviceToken).where(
        DeviceToken.user_id.not_in(select(User.id).where(User.morning_push.is_(True) | User.afternoon_push.is_(True)))))
    print(f"휴대폰은 등록됐지만 알림을 안 켠 계정의 휴대폰: {off}대")
    if not Path("/etc/cron.d").exists():
        print("(예약 확인은 서버에서: cat /etc/cron.d/saju-morning, 기록: tail /var/log/saju-morning.log)")
    return 0


def test_push(email: str, slot: str = "morning") -> int:
    from .services import push

    if slot not in SLOTS:
        print("시간대는 morning 이나 afternoon 이에요.", file=sys.stderr)
        return 1
    sender = push.sender()
    if sender is None:
        print(f"Firebase 키 문제: {push.key_problem()}", file=sys.stderr)
        return 1
    db = next(get_db())
    user = db.scalar(select(User).where(User.email == email.lower()))
    if user is None:
        print("그 이메일로 가입한 계정이 없어요.", file=sys.stderr)
        return 1
    msg = _fortune_message(db, user, slot) or ("시험 알림", "알림이 잘 와요.")
    n = _send_to_user(db, sender, user, *msg)
    db.commit()
    print(f"휴대폰 {n}대에 보냈어요." if n else "보낼 휴대폰이 없어요. 앱에서 아침 알림을 켰는지 확인해 주세요.")
    return 0 if n else 1


def purge_withdrawn(dry_run: bool = False, days: int = 30) -> int:
    """탈퇴하고 days 일 지난 계정을 지운다. 프로필·결과·보관함·문의·포인트는 연쇄 삭제,
    결제 기록(purchases)은 전자상거래법 보관(5년)을 위해 회원 연결만 끊고 남는다(ondelete SET NULL)."""
    from datetime import datetime, timedelta, timezone

    db = next(get_db())
    cutoff = datetime.now(timezone.utc) - timedelta(days=days)
    users = list(db.scalars(select(User).where(User.status == "withdrawn", User.withdrawn_at < cutoff)))
    for u in users:
        if not dry_run:
            db.delete(u)
    if not dry_run:
        db.commit()
    print(f"{datetime.now():%Y-%m-%d %H:%M} 탈퇴 {days}일 지난 계정 {len(users)}개 {'(지우지 않음, 시험)' if dry_run else '지움'}")
    return 0


def ai_test() -> int:
    from .core.config import get_settings
    from .services import ai

    s = get_settings()
    if not ai.key_ready():
        print("AI 키가 없어요. infra/.env 에 SAJU_ANTHROPIC_API_KEY=... 를 넣고 서버를 다시 켜 주세요.", file=sys.stderr)
        return 1
    print(f"모델: {s.ai_model} 에 시험 질문을 보내요…")
    try:
        a = ai.ask("시험용 자료: 일간 갑목, 오행 고름.", [], "한 문장으로 인사만 해 주세요.")
    except ai.AiUnavailable as e:
        print(f"실패했어요({e}). auth 면 키가 틀린 것, connection 이면 서버 인터넷 연결, "
              "rate_limit 이면 사용 한도·결제 정보를 확인해 주세요.", file=sys.stderr)
        return 1
    print(f"성공! 답: {a.text[:200]}")
    return 0


def main(argv: list[str]) -> int:
    if argv and argv[0] == "purge-withdrawn":
        return purge_withdrawn(dry_run="--dry-run" in argv[1:])
    if argv and argv[0] == "send-morning":
        return send_morning(dry_run="--dry-run" in argv[1:])
    if argv == ["ai-test"]:
        return ai_test()
    if argv == ["push-status"]:
        return push_status()
    if len(argv) in (2, 3) and argv[0] == "test-push":
        return test_push(argv[1], argv[2] if len(argv) == 3 else "morning")
    if len(argv) == 2 and argv[0] == "make-admin":
        return make_admin(argv[1])
    if len(argv) in (2, 3) and argv[0] == "import-contents" and argv[2:] in ([], ["--update"]):
        return import_contents(argv[1], update=argv[2:] == ["--update"])
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
