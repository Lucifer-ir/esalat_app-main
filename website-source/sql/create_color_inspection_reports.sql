-- Adds server-side color inspection archive used by the app and API.
CREATE TABLE IF NOT EXISTS color_inspection_reports (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id BIGINT UNSIGNED NOT NULL,
    customer_name VARCHAR(255) NOT NULL DEFAULT '',
    vehicle_model VARCHAR(180) NOT NULL DEFAULT '',
    report_date VARCHAR(32) NOT NULL DEFAULT '',
    report_data LONGTEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_color_inspection_user_updated (user_id, updated_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
