-- Run once if the column is missing (soft-delete zones without breaking FK from orders).
ALTER TABLE delivery_type
  ADD COLUMN isActive TINYINT(1) NOT NULL DEFAULT 1;
