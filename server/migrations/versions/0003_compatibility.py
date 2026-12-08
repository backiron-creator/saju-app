"""궁합 결과 테이블

Revision ID: 0003
Revises: 0002
Create Date: 2026-12-08
"""
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql as pg

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None

UUID = pg.UUID(as_uuid=True)
TS = sa.DateTime(timezone=True)
NOW = sa.text("now()")


def upgrade() -> None:
    op.create_table(
        "compatibility_reports",
        sa.Column("id", UUID, primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", UUID, sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True),
        sa.Column("profile_id", UUID, sa.ForeignKey("profiles.id", ondelete="CASCADE"), nullable=False),
        sa.Column("partner_profile_id", UUID, sa.ForeignKey("profiles.id", ondelete="CASCADE"), nullable=False,
                  index=True),
        sa.Column("relation_type", sa.Text(), nullable=False),
        sa.Column("score", sa.Integer(), nullable=False),
        sa.Column("result", pg.JSONB(), nullable=False),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
        sa.Column("updated_at", TS, nullable=False, server_default=NOW),
        sa.UniqueConstraint("profile_id", "partner_profile_id", "relation_type"),
        sa.CheckConstraint("relation_type IN ('lover', 'spouse', 'family', 'friend', 'business')",
                           name="compatibility_relation_check"),
        sa.CheckConstraint("profile_id <> partner_profile_id", name="compatibility_two_profiles_check"),
    )


def downgrade() -> None:
    op.drop_table("compatibility_reports")
