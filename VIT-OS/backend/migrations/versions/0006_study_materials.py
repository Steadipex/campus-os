"""Add private study materials."""
import sqlalchemy as sa
from alembic import op

revision = "0006_study_materials"
down_revision = "0005_attendance_and_throttle"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "study_materials",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("owner_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("title", sa.String(200), nullable=False),
        sa.Column("pdf", sa.LargeBinary(), nullable=False),
    )
    op.create_index("ix_study_materials_owner_id", "study_materials", ["owner_id"])


def downgrade():
    op.drop_table("study_materials")
