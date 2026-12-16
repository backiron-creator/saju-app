"""앱 활성화: 운세 일기(적중 체크)와 소원 빌기·부적

Revision ID: 0014
Revises: 0013
Create Date: 2026-12-16
"""
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql as pg

revision = "0014"
down_revision = "0013"
branch_labels = None
depends_on = None


def upgrade() -> None:
    now = sa.text("now()")
    op.create_table(
        "fortune_diary",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("user_id", pg.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False,
                  index=True),
        sa.Column("profile_id", pg.UUID(as_uuid=True), sa.ForeignKey("profiles.id", ondelete="CASCADE"),
                  nullable=False),
        sa.Column("day", sa.Date(), nullable=False),
        sa.Column("hit", sa.String(10), nullable=False),
        sa.Column("mood", sa.String(10)),
        sa.Column("memo", sa.String(300), nullable=False, server_default=""),
        sa.Column("score", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=now),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=now),
        sa.UniqueConstraint("profile_id", "day"),
        sa.CheckConstraint("hit IN ('yes', 'some', 'no')", name="fortune_diary_hit_check"),
    )
    op.create_table(
        "wishes",
        sa.Column("id", pg.UUID(as_uuid=True), primary_key=True),
        sa.Column("user_id", pg.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False,
                  index=True),
        sa.Column("category", sa.String(20), nullable=False),
        sa.Column("text", sa.String(100), nullable=False),
        sa.Column("design", sa.String(20), nullable=False),
        sa.Column("color", sa.String(10), nullable=False),
        sa.Column("season", sa.String(20), nullable=False),
        sa.Column("points", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("fulfilled_at", sa.DateTime(timezone=True)),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=now, index=True),
    )


def downgrade() -> None:
    op.drop_table("wishes")
    op.drop_table("fortune_diary")
