"""移除過敏相關欄位、屬性、限制原因與事件回報類型。

Revision ID: 0012
Revises: 0011
"""
import re
from pathlib import Path

from alembic import op

revision = "0012"
down_revision = "0011"
branch_labels = None
depends_on = None

SQL_DIR = Path(__file__).resolve().parents[2] / "app" / "db" / "sql"


def upgrade() -> None:
    raw = op.get_bind().connection
    with raw.cursor() as cur:
        cur.execute((SQL_DIR / "0012_remove_allergy.sql").read_text(encoding="utf-8"))


def downgrade() -> None:
    # 補回 ref.constraint_reason 與 participant.strict_allergy 結構（不含已刪除的歷史過敏原明細）
    op.execute(
        "INSERT INTO ref.constraint_reason (reason, label_zh, min_risk_level, constraint_class) "
        "VALUES ('allergy', '過敏', 'critical', 'safety') ON CONFLICT (reason) DO NOTHING"
    )
    op.execute(
        "ALTER TABLE product.participant ADD COLUMN IF NOT EXISTS strict_allergy BOOLEAN NOT NULL DEFAULT FALSE"
    )
    op.execute("ALTER TABLE product.restaurant_report DROP CONSTRAINT IF EXISTS restaurant_report_kind_check")
    op.execute(
        "ALTER TABLE product.restaurant_report ADD CONSTRAINT restaurant_report_kind_check "
        "CHECK (kind IN ('wrong_info','allergic_reaction','closed','other'))"
    )
    op.execute("ALTER TABLE merchant.incident_report DROP CONSTRAINT IF EXISTS incident_report_severity_check")
    op.execute(
        "ALTER TABLE merchant.incident_report ADD CONSTRAINT incident_report_severity_check "
        "CHECK (severity IN ('allergic_reaction','wrong_info','other'))"
    )
    # 事故緊急煞車函式還原為 0003 版本（allergic_reaction 會暫停該店所有正向聲明）
    original = (SQL_DIR / "0003_merchant_declaration.sql").read_text(encoding="utf-8")
    function = re.search(r"CREATE FUNCTION merchant\.incident_kill_switch\(\).*?END \$\$;", original, re.S).group(0)
    raw = op.get_bind().connection
    with raw.cursor() as cur:
        cur.execute(function.replace("CREATE FUNCTION", "CREATE OR REPLACE FUNCTION", 1))
