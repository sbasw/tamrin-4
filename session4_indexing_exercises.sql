-- ============================================================
-- DataPulse | جلسه ۴: ایندکس‌گذاری هوشمند و بهینه‌سازی عملکرد
-- توضیح: این فایل بر اساس نام‌های فرضی جدول‌ها نوشته شده
--        (users, orders, products, stores).
--        قبل از اجرا، اسامی جدول/ستون‌ها رو با اسکیمای واقعی
--        DataPulse تطبیق بده.
-- ============================================================


-- ============================================================
-- تمرین ۱: آنالیز کوئری کاربران برتر
-- ============================================================

-- گام ۱: اجرای کوئری با EXPLAIN ANALYZE قبل از هر تغییری
-- (خروجی رو ذخیره کن تا با بعد از ایندکس مقایسه کنی)
EXPLAIN ANALYZE
SELECT u.id, u.name, COUNT(o.id) AS total_orders, SUM(o.total_amount) AS total_spent
FROM users u
JOIN orders o ON o.user_id = u.id
GROUP BY u.id, u.name
ORDER BY total_spent DESC
LIMIT 10;

-- گام ۲ و ۳: بر اساس WHERE / JOIN / ORDER BY این کوئری،
-- فیلد کلیدی برای join و فیلتر user_id روی orders هست.
-- چون GROUP BY و JOIN روی user_id انجام می‌شه، ایندکس زیر لازمه:

CREATE INDEX IF NOT EXISTS idx_orders_user_id
    ON orders (user_id);

-- گام ۴: اجرای دوباره کوئری بعد از ساخت ایندکس
EXPLAIN ANALYZE
SELECT u.id, u.name, COUNT(o.id) AS total_orders, SUM(o.total_amount) AS total_spent
FROM users u
JOIN orders o ON o.user_id = u.id
GROUP BY u.id, u.name
ORDER BY total_spent DESC
LIMIT 10;

-- گام ۵: زمان اجرا قبل/بعد رو یادداشت کن (در فایل گزارش جداگانه)


-- ============================================================
-- تمرین ۲: ایندکس‌گذاری هوشمند (ترکیبی / composite)
-- ============================================================

-- الف) گزارش فروش ماهانه: فیلتر روی user_id و created_at
CREATE INDEX IF NOT EXISTS idx_orders_user_created
    ON orders (user_id, created_at);

-- ب) وضعیت سفارشات: فیلتر روی status، مرتب‌سازی بر اساس created_at
CREATE INDEX IF NOT EXISTS idx_orders_status_created
    ON orders (status, created_at);

-- ج) محصولات پرفروش: فیلتر روی store_id و category، مرتب‌سازی بر اساس price
CREATE INDEX IF NOT EXISTS idx_products_store_category_price
    ON products (store_id, category, price);

-- تست هر کدوم با EXPLAIN ANALYZE، مثلاً:
EXPLAIN ANALYZE
SELECT *
FROM orders
WHERE status = 'paid'
ORDER BY created_at DESC
LIMIT 20;


-- ============================================================
-- تمرین ۳: ایندکس Partial برای محصولات فعال و موجود
-- ============================================================

-- فقط روی محصولاتی که فعال هستن (is_active = true)
-- و موجودی مثبت دارن (stock > 0) ایندکس می‌سازیم.
-- این ایندکس حجم کمتر و سرعت بیشتری نسبت به ایندکس کامل داره.

CREATE INDEX IF NOT EXISTS idx_products_active_in_stock
    ON products (store_id, category)
    WHERE is_active = true AND stock > 0;

-- تست:
EXPLAIN ANALYZE
SELECT id, name, price
FROM products
WHERE store_id = 1
  AND category = 'shoes'
  AND is_active = true
  AND stock > 0;


-- ============================================================
-- تمرین ۴: Covering Index برای گزارش فروش ماهانه
-- (Index-Only Scan — بدون مراجعه به جدول اصلی)
-- ============================================================

-- کوئری گزارش فروش ماهانه به created_at (فیلتر ماه)،
-- store_id (دسته‌بندی) و total_amount (جمع‌بندی) نیاز داره.
-- با INCLUDE، فیلدهای غیر کلیدی رو هم به ایندکس اضافه می‌کنیم
-- تا پستگرس مجبور نباشه به heap برگرده.

CREATE INDEX IF NOT EXISTS idx_orders_monthly_report_covering
    ON orders (created_at, store_id)
    INCLUDE (total_amount);

-- تست: باید در پلن اجرا "Index Only Scan" ببینی
EXPLAIN ANALYZE
SELECT store_id, DATE_TRUNC('month', created_at) AS month, SUM(total_amount)
FROM orders
WHERE created_at >= '2026-01-01' AND created_at < '2026-02-01'
GROUP BY store_id, DATE_TRUNC('month', created_at);


-- ============================================================
-- بخش مدیریت و نگهداری ایندکس‌ها
-- ============================================================

-- ۱) گزارش استفاده از هر ایندکس (idx_scan = تعداد دفعات استفاده)
SELECT schemaname, relname AS table_name, indexrelname AS index_name,
       idx_scan, idx_tup_read, idx_tup_fetch
FROM pg_stat_user_indexes
ORDER BY idx_scan ASC;

-- ۲) ایندکس‌های بلااستفاده (idx_scan = 0) — کاندید حذف
SELECT schemaname, relname AS table_name, indexrelname AS index_name,
       pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE idx_scan = 0
ORDER BY pg_relation_size(indexrelid) DESC;

-- ۳) درصد استفاده از ایندکس در برابر Sequential Scan روی هر جدول
SELECT relname AS table_name,
       seq_scan, idx_scan,
       CASE WHEN (seq_scan + idx_scan) = 0 THEN 0
            ELSE ROUND(100.0 * idx_scan / (seq_scan + idx_scan), 2)
       END AS index_usage_percent
FROM pg_stat_all_tables
ORDER BY index_usage_percent ASC;

-- ۴) بازسازی ایندکس در صورت فرگمنتاسیون (وقتی سرعت افت کرده)
-- REINDEX INDEX idx_orders_user_id;
-- REINDEX TABLE orders;

-- ۵) کوئری‌های کند (نیاز به فعال بودن extension pg_stat_statements)
-- CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
SELECT query, calls, total_exec_time, mean_exec_time
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;


-- ============================================================
-- Materialized View برای گزارش فروش ماهانه (تکلیف بند ۵)
-- ============================================================

CREATE MATERIALIZED VIEW IF NOT EXISTS mv_monthly_sales_report AS
SELECT store_id,
       DATE_TRUNC('month', created_at) AS sales_month,
       COUNT(*) AS total_orders,
       SUM(total_amount) AS total_revenue
FROM orders
GROUP BY store_id, DATE_TRUNC('month', created_at);

-- برای رفرش دستی (چون Materialized View خودکار آپدیت نمی‌شه):
-- REFRESH MATERIALIZED VIEW mv_monthly_sales_report;

-- تست سرعت گزارش با Materialized View در مقابل کوئری مستقیم:
EXPLAIN ANALYZE
SELECT * FROM mv_monthly_sales_report
WHERE store_id = 1
ORDER BY sales_month DESC;
