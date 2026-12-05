-- Persist the selected logo separately for every expert report.
-- Existing reports default to the requested Vokala logo.
ALTER TABLE accident_reports ADD COLUMN letterhead_logo VARCHAR(20) NOT NULL DEFAULT 'vokala';
ALTER TABLE damage_reports ADD COLUMN letterhead_logo VARCHAR(20) NOT NULL DEFAULT 'vokala';
ALTER TABLE price_drop_reports ADD COLUMN letterhead_logo VARCHAR(20) NOT NULL DEFAULT 'vokala';
ALTER TABLE expertise_reports ADD COLUMN letterhead_logo VARCHAR(20) NOT NULL DEFAULT 'vokala';
