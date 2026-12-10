"""오운완(오늘의 운세 완료) 출석: 도장을 어떻게 찍었는지(via) 남긴다

Revision ID: 0012
Revises: 0011
Create Date: 2026-12-10
"""
import sqlalchemy as sa
from alembic import op

revision = "0012"
down_revision = "0011"
branch_labels = None
depends_on = None


def upgrade() -> None:
    # fortune: 오늘의 운세를 보고 찍힘 | button: 출석 화면 버튼(예전 앱)
    op.add_column("attendance", sa.Column("via", sa.String(10), nullable=False, server_default="button"))


def downgrade() -> None:
    op.drop_column("attendance", "via")
