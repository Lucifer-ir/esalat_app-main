-- اصالت خودرو: افزودن ستون‌های موردنیاز API برای ذخیره/ویرایش فرم‌های کارشناسی
-- این فایل را فقط روی دیتابیس اصلی برنامه اجرا کنید.
-- قبل از اجرا از دیتابیس بکاپ بگیرید.
-- ساختار دیتابیس ارسالی کاربر بررسی شد و ستون‌های زیر در آن وجود نداشتند.

ALTER TABLE `expertise_reports`
    ADD COLUMN `expert_electronic_signature` LONGTEXT NULL;

ALTER TABLE `accident_reports`
    ADD COLUMN `expert_electronic_signature` LONGTEXT NULL;

ALTER TABLE `damage_reports`
    ADD COLUMN `expert_electronic_signature` LONGTEXT NULL,
    ADD COLUMN `market_value` VARCHAR(100) NULL;

ALTER TABLE `price_drop_reports`
    ADD COLUMN `expert_electronic_signature` LONGTEXT NULL,
    ADD COLUMN `market_value` VARCHAR(100) NULL;

-- کنترل نتیجه:
SELECT TABLE_NAME, COLUMN_NAME, COLUMN_TYPE
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND COLUMN_NAME IN ('expert_electronic_signature', 'market_value')
  AND TABLE_NAME IN ('expertise_reports', 'accident_reports', 'damage_reports', 'price_drop_reports')
ORDER BY TABLE_NAME, COLUMN_NAME;
