"""오후 운세 알림: 오전 알림에 더해 오후에 한 번 더

Revision ID: 0013
Revises: 0012
Create Date: 2026-12-15
"""
import sqlalchemy as sa
from alembic import op

revision = "0013"
down_revision = "0012"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("users", sa.Column("afternoon_push", sa.Boolean(), nullable=False, server_default=sa.false()))
    op.add_column("users", sa.Column("afternoon_hour", sa.SmallInteger(), nullable=False, server_default="15"))
    op.add_column("users", sa.Column("afternoon_sent_on", sa.Date()))
    op.create_check_constraint("users_afternoon_hour_check", "users", "afternoon_hour BETWEEN 12 AND 23")
    # 이미 아침 알림을 켠 사람은 오후 알림도 켜 둔다(앱 설정에서 따로 끌 수 있음)
    op.execute("UPDATE users SET afternoon_push = morning_push")


def downgrade() -> None:
    op.drop_constraint("users_afternoon_hour_check", "users", type_="check")
    op.drop_column("users", "afternoon_sent_on")
    op.drop_column("users", "afternoon_hour")
    op.drop_column("users", "afternoon_push")
