"""초기 테이블 (계획서 7개 + refresh_tokens)

Revision ID: 0001
Revises:
Create Date: 2026-12-04
"""
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql as pg

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None

UUID = pg.UUID(as_uuid=True)
NOW = sa.text("now()")
TS = sa.DateTime(timezone=True)


def upgrade() -> None:
    op.execute("CREATE EXTENSION IF NOT EXISTS citext")

    op.create_table(
        "users",
        sa.Column("id", UUID, primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("email", pg.CITEXT(), nullable=False, unique=True),
        sa.Column("password_hash", sa.Text(), nullable=False),
        sa.Column("status", sa.Text(), nullable=False, server_default="active"),
        sa.Column("withdrawn_at", TS),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
        sa.CheckConstraint("status IN ('active', 'withdrawn')", name="users_status_check"),
    )
    op.create_table(
        "consents",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("user_id", UUID, sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True),
        sa.Column("kind", sa.Text(), nullable=False),
        sa.Column("version", sa.Text(), nullable=False),
        sa.Column("agreed_at", TS, nullable=False, server_default=NOW),
    )
    op.create_table(
        "refresh_tokens",
        sa.Column("jti", sa.Text(), primary_key=True),
        sa.Column("user_id", UUID, sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True),
        sa.Column("expires_at", TS, nullable=False),
        sa.Column("revoked_at", TS),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
    )
    op.create_table(
        "profiles",
        sa.Column("id", UUID, primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", UUID, sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True),
        sa.Column("nickname", sa.Text(), nullable=False),
        sa.Column("relation", sa.Text(), nullable=False, server_default="self"),
        sa.Column("gender", sa.Text(), nullable=False),
        sa.Column("calendar_type", sa.Text(), nullable=False),
        sa.Column("is_leap_month", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("birth_enc", pg.BYTEA(), nullable=False),
        sa.Column("hour_unknown", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("timezone", sa.Text(), nullable=False, server_default="Asia/Seoul"),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
        sa.Column("updated_at", TS, nullable=False, server_default=NOW),
        sa.CheckConstraint("relation IN ('self', 'family', 'friend', 'partner')", name="profiles_relation_check"),
        sa.CheckConstraint("gender IN ('male', 'female')", name="profiles_gender_check"),
        sa.CheckConstraint("calendar_type IN ('solar', 'lunar')", name="profiles_calendar_check"),
    )
    op.create_table(
        "saju_results",
        sa.Column("id", UUID, primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("profile_id", UUID, sa.ForeignKey("profiles.id", ondelete="CASCADE"), nullable=False, index=True),
        sa.Column("calc_version", sa.Text(), nullable=False),
        sa.Column("data_version", sa.Text(), nullable=False),
        sa.Column("input_hash", sa.Text(), nullable=False),
        sa.Column("result", pg.JSONB(), nullable=False),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
        sa.UniqueConstraint("profile_id", "calc_version", "input_hash"),
    )
    op.create_table(
        "contents",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("category", sa.Text(), nullable=False),
        sa.Column("key", sa.Text(), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column("status", sa.Text(), nullable=False, server_default="draft"),
        sa.Column("version", sa.Integer(), nullable=False, server_default="1"),
        sa.Column("updated_by", UUID),
        sa.Column("updated_at", TS, nullable=False, server_default=NOW),
        sa.UniqueConstraint("category", "key", "version"),
        sa.CheckConstraint("status IN ('draft', 'reviewed', 'published')", name="contents_status_check"),
    )
    op.create_table(
        "fortune_cache",
        sa.Column("profile_id", UUID, sa.ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("period", sa.Text(), primary_key=True),
        sa.Column("period_key", sa.Text(), primary_key=True),
        sa.Column("result", pg.JSONB(), nullable=False),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
    )
    op.create_table(
        "admin_audit_logs",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("admin_id", UUID, nullable=False),
        sa.Column("action", sa.Text(), nullable=False),
        sa.Column("target_type", sa.Text(), nullable=False),
        sa.Column("target_id", sa.Text(), nullable=False),
        sa.Column("created_at", TS, nullable=False, server_default=NOW),
    )


def downgrade() -> None:
    for t in ("admin_audit_logs", "fortune_cache", "contents", "saju_results", "profiles",
              "refresh_tokens", "consents", "users"):
        op.drop_table(t)
