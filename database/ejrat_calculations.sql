-- اجرت‌المثل خودرو: ذخیره محاسبات کاربران
-- قبل از اجرا از دیتابیس نسخه پشتیبان تهیه کنید.
CREATE TABLE IF NOT EXISTS `ejrat_calculations` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `vehicle_value` BIGINT UNSIGNED NOT NULL,
    `vehicle_category` VARCHAR(24) NOT NULL,
    `stopped_days` INT UNSIGNED NOT NULL,
    `rate_percent` DECIMAL(4,3) NOT NULL,
    `daily_amount` BIGINT UNSIGNED NOT NULL,
    `total_amount` BIGINT UNSIGNED NOT NULL,
    `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_ejrat_user_created` (`user_id`, `created_at`),
    KEY `idx_ejrat_category` (`vehicle_category`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
