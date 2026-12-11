"""Add user-owned courses."""
from alembic import op
import sqlalchemy as sa

revision = "0004_courses"
down_revision = "0003_exams"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "courses",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("owner_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("code", sa.String(20), nullable=False),
        sa.Column("name", sa.String(200), nullable=False),
        sa.Column("faculty", sa.String(150), nullable=False),
    )
    op.create_index("ix_courses_owner_id", "courses", ["owner_id"])


def downgrade():
    op.drop_table("courses")
