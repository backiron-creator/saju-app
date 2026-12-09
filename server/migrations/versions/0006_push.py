"""아침 운세 알림: 알림 받을 휴대폰(device_tokens), 사용자별 알림 설정

Revision ID: 0006
Revises: 0005
Create Date: 2026-12-09
"""
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql as pg

revision = "0006"
down_revision = "0005"
branch_labels = None
depends_on = None

TS = sa.DateTime(timezone=True)
NOW = sa.text("now()")


def upgrade() -> None:
    op.add_column("users", sa.Column("morning_push", sa.Boolean(), nullable=False, server_default=sa.false()))
    op.add_column("users", sa.Column("push_hour", sa.SmallInteger(), nullable=False, server_default="8"))
    op.add_column("users", sa.Column("morning_sent_on", sa.Date()))
    op.create_check_constraint("users_push_hour_check", "users", "push_hour BETWEEN 0 AND 23")
    op.create_table(
        "device_tokens",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("user_id", pg.UUID(as_uuid=True), sa.ForeignKey("users.id", ondelete="CASCADE"),
                  nullable=False, index=True),
        sa.Column("token", sa.Text(), nullable=False, unique=True),
        sa.Column("platform", sa.Text(), nullable=False, server_default="android"),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
        sa.Column("updated_at", TS, nullable=False, server_default=NOW),
    )
    op.create_index("users_morning_push_hour", "users", ["push_hour"], postgresql_where=sa.text("morning_push"))


def downgrade() -> None:
    op.drop_index("users_morning_push_hour", table_name="users")
    op.drop_table("device_tokens")
    op.drop_constraint("users_push_hour_check", "users")
    op.drop_column("users", "morning_sent_on")
    op.drop_column("users", "push_hour")
    op.drop_column("users", "morning_push")
