"""고객지원: 자주 묻는 질문(faqs), 1:1 문의(inquiries)

Revision ID: 0005
Revises: 0004
Create Date: 2026-12-08
"""
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql as pg

revision = "0005"
down_revision = "0004"
branch_labels = None
depends_on = None

TS = sa.DateTime(timezone=True)
NOW = sa.text("now()")

# 앱이 지금 실제로 하는 일만 적은 첫 FAQ. 운영자 웹에서 고치거나 숨길 수 있다.
SEED = [
    ("사주·운세", "태어난 시간을 몰라도 사주를 볼 수 있나요?",
     "네. 시간 모름으로 등록하면 시주(태어난 시간의 기둥)를 비워 두고 연·월·일주로 풀이해요. "
     "절기가 바뀌는 날에 태어났다면 월주가 두 가지일 수 있어 두 후보를 함께 보여 드려요."),
    ("사주·운세", "음력 생일이나 윤달은 어떻게 입력하나요?",
     "프로필 입력에서 음력을 고르고, 윤달에 태어났다면 윤달을 켜 주세요. 음력은 2050년 11월 18일까지 입력할 수 있어요."),
    ("사주·운세", "해외에서 태어났는데 정확한가요?",
     "지금은 한국에서 태어난 경우를 기준으로 계산해요. 해외 출생 시간대는 준비 중이에요."),
    ("사주·운세", "오늘의 운세는 다시 열면 바뀌나요?",
     "같은 날 같은 프로필이면 몇 번을 열어도 같은 결과가 나와요. 날짜가 바뀌면 새 운세가 나와요."),
    ("궁합", "궁합 점수는 어떻게 정해지나요?",
     "두 사람의 일간, 일지(배우자 자리), 띠, 오행 분포를 정해 둔 규칙으로 비교해 점수를 내요. "
     "결과 화면 아래 '이렇게 봤어요'에서 기준을 볼 수 있어요. 궁합은 참고용이에요."),
    ("계정", "프로필은 몇 명까지 등록할 수 있나요?", "본인과 가족, 친구를 합쳐 10명까지 등록할 수 있어요."),
    ("기타", "운세 결과를 믿고 결정해도 되나요?",
     "운세와 궁합은 참고·오락 목적이에요. 건강, 투자, 법률 같은 중요한 결정은 꼭 전문가와 상의해 주세요."),
]


def upgrade() -> None:
    faqs = op.create_table(
        "faqs",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("category", sa.Text(), nullable=False),
        sa.Column("question", sa.Text(), nullable=False),
        sa.Column("answer", sa.Text(), nullable=False),
        sa.Column("sort_order", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("published", sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
        sa.Column("updated_at", TS, nullable=False, server_default=NOW),
    )
    op.create_table(
        "inquiries",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("user_id", pg.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"),
                  nullable=False, index=True),
        sa.Column("category", sa.Text(), nullable=False),
        sa.Column("title", sa.Text(), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column("status", sa.Text(), nullable=False, server_default="open"),
        sa.Column("answer", sa.Text()),
        sa.Column("answered_by", pg.UUID(as_uuid=True)),
        sa.Column("answered_at", TS),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
        sa.CheckConstraint("status IN ('open', 'answered')", name="inquiries_status_check"),
    )
    op.create_index("inquiries_status_created", "inquiries", ["status", "created_at"])
    op.bulk_insert(faqs, [{"category": c, "question": q, "answer": a, "sort_order": i * 10}
                          for i, (c, q, a) in enumerate(SEED)])


def downgrade() -> None:
    op.drop_index("inquiries_status_created", table_name="inquiries")
    op.drop_table("inquiries")
    op.drop_table("faqs")
