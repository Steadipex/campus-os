"""Add personal exam schedules."""
from alembic import op
import sqlalchemy as sa

revision = "0003_exams"
down_revision = "0002_task_due_date"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table("exams",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("owner_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("title", sa.String(200), nullable=False),
        sa.Column("exam_date", sa.Date(), nullable=False),
        sa.Column("venue", sa.String(100), nullable=False))
    op.create_index("ix_exams_owner_id", "exams", ["owner_id"])


def downgrade():
    op.drop_table("exams")
