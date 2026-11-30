-- 0012：完整移除過敏相關欄位、屬性、限制原因與事件／回報類型

-- 1. 移除參與者的嚴格過敏模式欄位
ALTER TABLE product.participant DROP COLUMN IF EXISTS strict_allergy;

-- 2. 更新使用者回報類型約束（移除 allergic_reaction，既有資料轉為 wrong_info）
UPDATE product.restaurant_report SET kind = 'wrong_info' WHERE kind = 'allergic_reaction';
ALTER TABLE product.restaurant_report DROP CONSTRAINT IF EXISTS restaurant_report_kind_check;
ALTER TABLE product.restaurant_report
  ADD CONSTRAINT restaurant_report_kind_check CHECK (kind IN ('wrong_info', 'closed', 'other'));

-- 3. 更新商家事故嚴重程度約束（移除 allergic_reaction，既有資料轉為 wrong_info）
UPDATE merchant.incident_report SET severity = 'wrong_info' WHERE severity = 'allergic_reaction';
ALTER TABLE merchant.incident_report DROP CONSTRAINT IF EXISTS incident_report_severity_check;
ALTER TABLE merchant.incident_report
  ADD CONSTRAINT incident_report_severity_check CHECK (severity IN ('wrong_info', 'other'));

-- 4. 更新事故緊急煞車觸發器函式，僅針對 wrong_info 暫停正向聲明
CREATE OR REPLACE FUNCTION merchant.incident_kill_switch() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.severity = 'wrong_info' THEN
    UPDATE enrichment.restaurant_attribute_evidence e SET status = 'suspended', suspended_by_incident = NEW.incident_id
      FROM ref.attribute a
     WHERE a.attribute_code = e.attribute_code AND e.restaurant_id = NEW.restaurant_id AND e.declaration_id IS NOT NULL AND e.status = 'active'
       AND ((a.attribute_type = 'avoid' AND e.state IN ('CONFIRMED_ABSENT','LIKELY_ABSENT')) OR (a.attribute_type = 'require' AND e.state IN ('CONFIRMED_PRESENT','LIKELY_PRESENT')))
       AND (NEW.attribute_code IS NULL OR NEW.attribute_code = e.attribute_code);
  END IF;
  RETURN NEW;
END $$;

-- 5. 清理 8 項過敏原屬性及其關聯資料
UPDATE product.restaurant_report SET attribute_code = NULL
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
UPDATE merchant.incident_report SET attribute_code = NULL
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
DELETE FROM product.participant_hard_constraint
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
DELETE FROM product.recommendation_constraint_check
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
ALTER TABLE merchant.declaration_item DISABLE TRIGGER item_guard_trg;
DELETE FROM merchant.declaration_item
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
ALTER TABLE merchant.declaration_item ENABLE TRIGGER item_guard_trg;
DELETE FROM enrichment.restaurant_attribute_evidence
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
DELETE FROM enrichment.restaurant_attribute_state
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
DELETE FROM ref.attribute_implication
  WHERE sub_attr IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten')
     OR super_attr IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');
DELETE FROM ref.attribute
  WHERE attribute_code IN ('peanut','tree_nut','shellfish','milk','egg','sesame','soy','gluten');

-- 6. 清理 'allergy' 限制原因
UPDATE product.participant_hard_constraint SET reason = 'unspecified' WHERE reason = 'allergy';
DELETE FROM ref.constraint_reason WHERE reason = 'allergy';
