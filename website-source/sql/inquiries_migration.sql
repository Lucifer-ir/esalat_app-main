-- Migration: inquiry services, wallet ledger reference, archive
-- Run once on the same MySQL database used by website-source/api.php.
CREATE TABLE IF NOT EXISTS inquiry_archive (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  service_id VARCHAR(64) NOT NULL,
  service_title VARCHAR(190) NOT NULL,
  amount BIGINT NOT NULL DEFAULT 0,
  status ENUM('processing','success','empty','failed') NOT NULL DEFAULT 'processing',
  request_key VARCHAR(80) NOT NULL,
  provider_reference VARCHAR(120) NULL,
  input_data JSON NULL,
  result_data JSON NULL,
  wallet_transaction_id BIGINT NULL,
  refunded TINYINT(1) NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  completed_at DATETIME NULL,
  UNIQUE KEY uq_inquiry_user_request (user_id, request_key),
  KEY idx_inquiry_user_created (user_id, created_at),
  KEY idx_inquiry_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Prices are stored in settings by the backend on first save.
-- Initial prices are applied by the backend defaults in inquiries_api.php.
-- Contract price is configurable with settings.sale_contract_price.

-- Existing wallet_transactions table in older installations may not have description.
SET @has_description := (
 SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'wallet_transactions' AND COLUMN_NAME = 'description'
);
SET @ddl := IF(@has_description = 0,
 'ALTER TABLE wallet_transactions ADD COLUMN description VARCHAR(255) NULL AFTER receipt',
 'SELECT 1');
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- Payment metadata for sale-contract wallet settlement.
ALTER TABLE sale_contracts
  ADD COLUMN IF NOT EXISTS payment_status VARCHAR(20) NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS payment_amount BIGINT NULL,
  ADD COLUMN IF NOT EXISTS paid_at DATETIME NULL,
  ADD COLUMN IF NOT EXISTS wallet_transaction_id BIGINT NULL;
