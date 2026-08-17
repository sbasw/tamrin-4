# گزارش ایندکس‌گذاری — DataPulse — جلسه ۴

## ۱. ایندکس‌های ساخته‌شده

| نام ایندکس | جدول | ستون‌ها | نوع | برای کدوم کوئری |
|---|---|---|---|---|
| idx_orders_user_id | orders | user_id | B-Tree | کاربران برتر (Join) |
| idx_orders_user_created | orders | user_id, created_at | B-Tree ترکیبی | گزارش فروش ماهانه |
| idx_orders_status_created | orders | status, created_at | B-Tree ترکیبی | وضعیت سفارشات |
| idx_products_store_category_price | products | store_id, category, price | B-Tree ترکیبی | محصولات پرفروش |
| idx_products_active_in_stock | products | store_id, category (WHERE) | Partial | محصولات فعال و موجود |
| idx_orders_monthly_report_covering | orders | created_at, store_id + INCLUDE(total_amount) | Covering | گزارش فروش (Index-Only Scan) |

## ۲. مقایسه زمان اجرا (قبل / بعد)

| کوئری | زمان قبل (ms) | زمان بعد (ms) | نسبت بهبود |
|---|---|---|---|
| کاربران برتر |  |  |  |
| وضعیت سفارشات |  |  |  |
| محصولات پرفروش |  |  |  |
| محصولات فعال (Partial) |  |  |  |
| گزارش فروش ماهانه (Covering) |  |  |  |

> عددها رو از خروجی `EXPLAIN ANALYZE` (مقدار `Execution Time`) پر کن.

## ۳. ایندکس‌های بلااستفاده

خروجی کوئری بخش «مدیریت و نگهداری» رو اینجا کپی کن — لیست ایندکس‌هایی با `idx_scan = 0`.

## ۴. کوئری‌های هنوز کند

لیست کوئری‌هایی که بعد از ایندکس‌گذاری هنوز کند هستن، برای بررسی جلسه بعد:

- ...

## ۵. Materialized View

نتیجه تست سرعت `mv_monthly_sales_report` در مقابل کوئری مستقیم روی جدول `orders`:

- زمان کوئری مستقیم: ...
- زمان با Materialized View: ...
