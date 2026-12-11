"""Initial CampusOS schema."""
from alembic import op
import sqlalchemy as sa

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    op.create_table("timetable_entries",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("course_code", sa.String(20), nullable=False),
        sa.Column("course_name", sa.String(200), nullable=False),
        sa.Column("slot", sa.String(50), nullable=False),
        sa.Column("venue", sa.String(100), nullable=False),
        sa.Column("faculty", sa.String(150), nullable=False),
        sa.Column("day", sa.String(12), nullable=False),
        sa.Column("start_time", sa.Time(), nullable=False),
        sa.Column("end_time", sa.Time(), nullable=False))
    for field in ("id", "course_code", "day"):
        op.create_index(f"ix_timetable_entries_{field}", "timetable_entries", [field])
    op.create_table("users",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("email", sa.String(320), nullable=False),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("password_hash", sa.String(255), nullable=False))
    op.create_index("ix_users_email", "users", ["email"], unique=True)
    op.create_table("user_sessions",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("token_hash", sa.String(64), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False))
    op.create_index("ix_user_sessions_user_id", "user_sessions", ["user_id"])
    op.create_index("ix_user_sessions_token_hash", "user_sessions", ["token_hash"], unique=True)
    op.create_table("tasks",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("owner_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("title", sa.String(200), nullable=False),
        sa.Column("completed", sa.Boolean(), nullable=False))
    op.create_index("ix_tasks_owner_id", "tasks", ["owner_id"])


def downgrade():
    op.drop_table("tasks")
    op.drop_table("user_sessions")
    op.drop_table("users")
    op.drop_table("timetable_entries")
