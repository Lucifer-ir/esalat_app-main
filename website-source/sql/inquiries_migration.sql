-- Ensure the existing wallet and contract tables exist on a fresh install too.
CREATE TABLE IF NOT EXISTS wallets (
  user_id INT NOT NULL PRIMARY KEY,
  balance BIGINT NOT NULL DEFAULT 0,
  last_monthly_charge DATETIME NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS wallet_transactions (
  id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  amount BIGINT NOT NULL,
  type VARCHAR(24) NOT NULL,
  status VARCHAR(24) NOT NULL DEFAULT 'pending',
  receipt MEDIUMTEXT NULL,
  description VARCHAR(255) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  processed_at DATETIME NULL,
  processed_by INT NULL,
  KEY idx_wallet_user (user_id),
  KEY idx_wallet_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sale_contracts (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  contract_number VARCHAR(100) NOT NULL DEFAULT '',
  seller_name VARCHAR(255) NOT NULL,
  buyer_name VARCHAR(255) NOT NULL,
  car_type VARCHAR(180) NOT NULL,
  car_plate VARCHAR(100) NOT NULL DEFAULT '',
  contract_data LONGTEXT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_sale_contracts_user_updated (user_id, updated_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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

-- Payment metadata for sale-contract wallet settlement (MySQL/MariaDB compatible).
SET @has_payment_status := (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_contracts' AND COLUMN_NAME='payment_status');
SET @ddl_contract_status := IF(@has_payment_status=0,'ALTER TABLE sale_contracts ADD COLUMN payment_status VARCHAR(20) NOT NULL DEFAULT ''pending''','SELECT 1');
PREPARE stmt_contract_status FROM @ddl_contract_status; EXECUTE stmt_contract_status; DEALLOCATE PREPARE stmt_contract_status;

SET @has_payment_amount := (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_contracts' AND COLUMN_NAME='payment_amount');
SET @ddl_contract_amount := IF(@has_payment_amount=0,'ALTER TABLE sale_contracts ADD COLUMN payment_amount BIGINT NULL','SELECT 1');
PREPARE stmt_contract_amount FROM @ddl_contract_amount; EXECUTE stmt_contract_amount; DEALLOCATE PREPARE stmt_contract_amount;

SET @has_paid_at := (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_contracts' AND COLUMN_NAME='paid_at');
SET @ddl_contract_paid_at := IF(@has_paid_at=0,'ALTER TABLE sale_contracts ADD COLUMN paid_at DATETIME NULL','SELECT 1');
PREPARE stmt_contract_paid_at FROM @ddl_contract_paid_at; EXECUTE stmt_contract_paid_at; DEALLOCATE PREPARE stmt_contract_paid_at;

SET @has_wallet_tx := (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_contracts' AND COLUMN_NAME='wallet_transaction_id');
SET @ddl_contract_wallet_tx := IF(@has_wallet_tx=0,'ALTER TABLE sale_contracts ADD COLUMN wallet_transaction_id BIGINT NULL','SELECT 1');
PREPARE stmt_contract_wallet_tx FROM @ddl_contract_wallet_tx; EXECUTE stmt_contract_wallet_tx; DEALLOCATE PREPARE stmt_contract_wallet_tx;

-- Add processed_by for legacy wallet tables if missing.
SET @has_processed_by := (
 SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'wallet_transactions' AND COLUMN_NAME = 'processed_by'
);
SET @ddl_processed := IF(@has_processed_by = 0,
 'ALTER TABLE wallet_transactions ADD COLUMN processed_by INT NULL',
 'SELECT 1');
PREPARE stmt_processed FROM @ddl_processed; EXECUTE stmt_processed; DEALLOCATE PREPARE stmt_processed;
