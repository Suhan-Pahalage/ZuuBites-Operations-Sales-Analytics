 --============================================================================================================================================================
    --=============================================================================================================

USE ZUUBites;
GO

-- Export order-level Delivered metrics for Q8 (Before, During, After Kottu Tuesday)
WITH order_line_metrics AS (
    SELECT
        o.Order_Id_Clean,
        o.Order_Placed_Clean,
        CAST(o.Order_Placed_Clean AS DATE) AS order_date,
        CASE
            WHEN DATENAME(WEEKDAY, o.Order_Placed_Clean) = 'Tuesday' THEN 'Tuesday'
            ELSE 'Other Days'
        END AS day_type,
        CASE
            WHEN CAST(o.Order_Placed_Clean AS DATE) BETWEEN '2025-04-01' AND '2025-06-30' THEN '1. Before (Apr 1 - Jun 30)'
            WHEN CAST(o.Order_Placed_Clean AS DATE) BETWEEN '2025-07-01' AND '2025-09-30' THEN '2. During (Jul 1 - Sep 30)'
            WHEN CAST(o.Order_Placed_Clean AS DATE) BETWEEN '2025-10-01' AND '2025-12-18' THEN '3. After (Oct 1 - Dec 18)'
        END AS promo_period,
        CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
            * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
            * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0)) AS line_net_revenue,
        (
            CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
            * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
            * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0))
        ) - (
            CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
            * CAST(m.unit_cost AS DECIMAL(18, 4))
        ) AS line_gross_profit
    FROM dbo.orders1 AS o
    JOIN dbo.order_items AS oi
        ON o.Order_ID_Clean = oi.Order_ID
    JOIN dbo.menu_items m
        ON oi.Item_Code_Clean = m.item_code
    WHERE o.Status_Clean = 'Delivered'
      AND CAST(o.Order_Placed_Clean AS DATE) BETWEEN '2025-04-01' AND '2025-12-18'
)
SELECT
    Order_Id_Clean,
    Order_Placed_Clean,
    order_date,
    promo_period,
    day_type,
    COUNT(*) AS line_count,
    CAST(ROUND(SUM(line_net_revenue), 2) AS DECIMAL(14, 2)) AS order_net_revenue,
    CAST(ROUND(SUM(line_gross_profit), 2) AS DECIMAL(14, 2)) AS order_gross_profit
FROM order_line_metrics
WHERE promo_period IS NOT NULL
GROUP BY
    Order_ID_Clean,
    Order_Placed_Clean,
    order_date,
    promo_period,
    day_type
ORDER BY
    order_date ASC,
    Order_Id_Clean ASC;