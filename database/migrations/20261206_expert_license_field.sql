-- افزودن شماره پروانه اختصاصی هر گزارش کارشناسی
-- قابل اجرای مجدد؛ در صورت وجود جدول/ستون، تغییری ایجاد نمی‌کند.

DELIMITER $$

DROP PROCEDURE IF EXISTS esalat_add_expert_license_column$$
CREATE PROCEDURE esalat_add_expert_license_column(
    IN p_table VARCHAR(64)
)
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = DATABASE() AND table_name = p_table
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = DATABASE()
          AND table_name = p_table
          AND column_name = 'expert_license'
    ) THEN
        SET @esalat_ddl = CONCAT(
            'ALTER TABLE `', REPLACE(p_table, '`', ''), '` ADD COLUMN `expert_license` VARCHAR(255) NULL'
        );
        PREPARE esalat_stmt FROM @esalat_ddl;
        EXECUTE esalat_stmt;
        DEALLOCATE PREPARE esalat_stmt;
    END IF;
END$$

CALL esalat_add_expert_license_column('accident_reports')$$
CALL esalat_add_expert_license_column('damage_reports')$$
CALL esalat_add_expert_license_column('price_drop_reports')$$
CALL esalat_add_expert_license_column('expertise_reports')$$

DROP PROCEDURE esalat_add_expert_license_column$$
DELIMITER ;
