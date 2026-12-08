-- Create ZuuBites database
CREATE DATABASE ZUUBites;
USE ZuuBites; -- go to ZuuBites database

-- 1. Row counts across tables
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM dbo.customers
UNION ALL
SELECT 'kitchens', COUNT(*) FROM dbo.kitchens
UNION ALL
SELECT 'menu_items', COUNT(*) FROM dbo.menu_items
UNION ALL
SELECT 'orders', COUNT(*) FROM dbo.orders
UNION ALL
SELECT 'order_items', COUNT(*) FROM dbo.order_items
UNION ALL
SELECT
    'unique_customers_by_nic',
    COUNT(DISTINCT NULLIF(LTRIM(RTRIM(NIC_Clean)), ''))
FROM dbo.customers;

SELECT * FROM dbo.customers;
SELECT * FROM dbo.orders;
SELECT * FROM dbo.order_items;

-- 2. 2025 Delivered orders & Net Revenue check
-- (Adjust column names to match your exact schema; use discount/100 if discount is stored as e.g. 10 instead of 0.10)
SELECT
    COUNT(DISTINCT o.Order_id_Clean) AS delivered_orders_2025,
    SUM(
        CAST(oi.Qty_Clean_Positive AS DECIMAL(18,4))
        * CAST(oi.Unit_Price_Clean AS DECIMAL(18,4))
        * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18,6)), 0))
    ) AS net_revenue_2025
FROM dbo.orders AS o
JOIN dbo.order_items  AS oi
    ON o.Order_Id_Clean = oi.Order_ID
WHERE o.Status_CLeaned = 'Delivered'
  AND YEAR(o.Order_Placd_Clean) = 2025;