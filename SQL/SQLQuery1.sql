CREATE DATABASE ZUUBites;
USE ZuuBites;

-- 1. Row counts across tables
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM dbo.customers
UNION ALL
SELECT 'kitchens', COUNT(*) FROM dbo.kitchens
UNION ALL
SELECT 'menu_items', COUNT(*) FROM dbo.menu_items
UNION ALL
SELECT 'orders', COUNT(*) FROM dbo.orders
UNION ALL
SELECT 'order_items', COUNT(*) FROM dbo.order_items;

