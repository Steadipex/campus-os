"""Add optional task due dates."""
from alembic import op
import sqlalchemy as sa

revision = "0002_task_due_date"
down_revision = "0001_initial"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column("tasks", sa.Column("due_date", sa.Date(), nullable=True))


def downgrade():
    op.drop_column("tasks", "due_date")
