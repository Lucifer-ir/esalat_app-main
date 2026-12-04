-- Esalat app expert forms: optional electronic signature and vehicle market value
-- MySQL 8.0.46 compatible. Safe to run repeatedly.

DELIMITER $$

DROP PROCEDURE IF EXISTS esalat_add_column_if_missing$$
CREATE PROCEDURE esalat_add_column_if_missing(
    IN p_table VARCHAR(64),
    IN p_column VARCHAR(64),
    IN p_definition VARCHAR(255)
)
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.tables
        WHERE table_schema = DATABASE() AND table_name = p_table
    ) AND NOT EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = DATABASE()
          AND table_name = p_table
          AND column_name = p_column
    ) THEN
        SET @esalat_ddl = CONCAT(
            'ALTER TABLE `', REPLACE(p_table, '`', ''), '` ADD COLUMN `',
            REPLACE(p_column, '`', ''), '` ', p_definition
        );
        PREPARE esalat_stmt FROM @esalat_ddl;
        EXECUTE esalat_stmt;
        DEALLOCATE PREPARE esalat_stmt;
    END IF;
END$$

CALL esalat_add_column_if_missing('expertise_reports', 'expert_electronic_signature', 'LONGTEXT NULL');
CALL esalat_add_column_if_missing('accident_reports', 'expert_electronic_signature', 'LONGTEXT NULL');
CALL esalat_add_column_if_missing('damage_reports', 'expert_electronic_signature', 'LONGTEXT NULL');
CALL esalat_add_column_if_missing('price_drop_reports', 'expert_electronic_signature', 'LONGTEXT NULL');
CALL esalat_add_column_if_missing('damage_reports', 'market_value', 'VARCHAR(100) NULL');
CALL esalat_add_column_if_missing('price_drop_reports', 'market_value', 'VARCHAR(100) NULL');

DROP PROCEDURE esalat_add_column_if_missing$$
DELIMITER ;
