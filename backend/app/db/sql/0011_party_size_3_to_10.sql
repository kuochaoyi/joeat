-- 將每筆聚餐人數限制從 2-20 調整為 3-10
UPDATE product.dining_session SET party_size = 3 WHERE party_size < 3;
UPDATE product.dining_session SET party_size = 10 WHERE party_size > 10;
ALTER TABLE product.dining_session DROP CONSTRAINT session_party_size;
ALTER TABLE product.dining_session ADD CONSTRAINT session_party_size
  CHECK (party_size IS NULL OR party_size BETWEEN 3 AND 10);
