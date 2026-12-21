"""부분 환불: 환불한 금액·회수한 포인트를 결제마다 적는다

7일 안에 일부를 쓴 결제는 남은 만큼만 환불하므로(환불 정책 3-2), 전액이 아닐 수 있다.
비어 있으면(예전 기록) 전액 환불로 본다.

Revision ID: 0015
Revises: 0014
Create Date: 2026-12-21
"""
import sqlalchemy as sa
from alembic import op

revision = "0015"
down_revision = "0014"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("purchases", sa.Column("refund_krw", sa.Integer()))
    op.add_column("purchases", sa.Column("refund_points", sa.Integer()))


def downgrade() -> None:
    op.drop_column("purchases", "refund_points")
    op.drop_column("purchases", "refund_krw")
