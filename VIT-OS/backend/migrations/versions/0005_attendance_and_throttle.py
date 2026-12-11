"""Persist course attendance and login rate limits."""
import sqlalchemy as sa
from alembic import op

revision = "0005_attendance_and_throttle"
down_revision = "0004_courses"
branch_labels = None
depends_on = None


def upgrade():
    with op.batch_alter_table("courses") as batch:
        batch.add_column(sa.Column("attended", sa.Integer(), nullable=False, server_default="0"))
        batch.add_column(sa.Column("held", sa.Integer(), nullable=False, server_default="0"))
        batch.create_check_constraint(
            "ck_courses_attendance", "attended >= 0 AND held >= attended AND held <= 10000"
        )
    op.create_table(
        "login_windows",
        sa.Column("client_key", sa.String(64), primary_key=True),
        sa.Column("window", sa.Integer(), nullable=False),
        sa.Column("attempts", sa.Integer(), nullable=False),
    )
    op.create_index("ix_login_windows_window", "login_windows", ["window"])


def downgrade():
    op.drop_table("login_windows")
    with op.batch_alter_table("courses") as batch:
        batch.drop_constraint("ck_courses_attendance", type_="check")
        batch.drop_column("held")
        batch.drop_column("attended")
