-- Run this once on the same MySQL database used by website-source/config.php.
CREATE TABLE IF NOT EXISTS sale_contracts (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id BIGINT UNSIGNED NOT NULL,
    contract_number VARCHAR(100) NOT NULL DEFAULT '',
    seller_name VARCHAR(255) NOT NULL,
    buyer_name VARCHAR(255) NOT NULL,
    car_type VARCHAR(180) NOT NULL,
    car_plate VARCHAR(100) NOT NULL DEFAULT '',
    contract_data LONGTEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_sale_contracts_user_updated (user_id, updated_at),
    KEY idx_sale_contracts_number (contract_number)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
