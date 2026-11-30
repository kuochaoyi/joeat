"""將每筆聚餐人數限制調整為 3 到 10 人。

Revision ID: 0011
Revises: 0010
"""
from pathlib import Path

from alembic import op

revision = "0011"
down_revision = "0010"
branch_labels = None
depends_on = None

SQL_DIR = Path(__file__).resolve().parents[2] / "app" / "db" / "sql"


def upgrade() -> None:
    raw = op.get_bind().connection
    with raw.cursor() as cur:
        cur.execute((SQL_DIR / "0011_party_size_3_to_10.sql").read_text(encoding="utf-8"))


def downgrade() -> None:
    op.execute("ALTER TABLE product.dining_session DROP CONSTRAINT session_party_size")
    op.execute(
        "ALTER TABLE product.dining_session ADD CONSTRAINT session_party_size "
        "CHECK (party_size IS NULL OR party_size BETWEEN 2 AND 20)"
    )
