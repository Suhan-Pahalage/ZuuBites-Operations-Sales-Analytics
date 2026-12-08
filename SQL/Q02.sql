USE ZUUBites;
GO
 
SELECT * FROM order_items;
SELECT * FROM kitchens;
SELECT * FROM dbo.orders1;

-- Step 1: Filter orders placed in calendar year 2025 and normalize discount rate
WITH order_2025_base AS (
    SELECT
        o.Order_ID_Clean,
        o.Kitchen_Clean,
        o.Status_Clean,
        -- Convert discount to decimal (e.g., 0.15 for 15%); divide by 100.0 if stored as whole numbers like 15
        COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0) AS discount_rate
    FROM dbo.orders1 AS o
    WHERE o.Order_Placed_Clean >= '2025-01-01T00:00:00'           -- Start of 2025
      AND o.Order_Placed_Clean <  '2025-12-19T00:00:00'           -- End of 2025 (Data until Dec 18, 2025)
),

-- Step 2: Calculate net item revenue per delivered 2025 order from order_items
delivered_2025_rev AS (
    SELECT
        b.Order_ID_Clean,
        b.Kitchen_Clean,
        -- Sum line-item net revenue: Qty * Unit Price * (1 - discount_rate)
        SUM(
            CAST(ABS(oi.Qty_Clean_Positive) AS DECIMAL(18, 4))
            * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
            * (1.0 - b.discount_rate)
        ) AS order_net_revenue
    FROM order_2025_base AS b
    JOIN dbo.order_items AS oi
        ON b.Order_Id_Clean = oi.Order_ID                        -- Match line items to 2025 orders
    WHERE b.Status_Clean = 'Delivered'                         -- Only completed deliveries generate recognized revenue
    GROUP BY
        b.Order_ID_Clean,
        b.Kitchen_Clean
),

-- Step 3: Aggregate active trading days, order volume/status counts, and net revenue by kitchen
kitchen_2025_stats AS (
    SELECT
        k.kitchen_name,
        k.opened_date,
        -- Count inclusive active days from max(2025-01-01, opened_date) through 2025-12-18
        CASE
            WHEN k.opened_date IS NULL OR k.opened_date > '2025-12-18' THEN 0
            WHEN k.opened_date > '2025-01-01'
                THEN DATEDIFF(DAY, k.opened_date, '2025-12-18') + 1
            ELSE DATEDIFF(DAY, '2025-01-01', '2025-12-18') + 1
        END AS trading_days,
        COUNT(DISTINCT b.Order_Id_Clean) AS orders_placed,       -- Total unique 2025 orders placed at the kitchen
        COUNT(DISTINCT CASE WHEN b.Status_Clean = 'Delivered' THEN b.Order_Id_Clean END) AS delivered_orders,
        COUNT(DISTINCT CASE WHEN b.Status_Clean = 'Cancelled' THEN b.Order_Id_Clean END) AS cancelled_orders,
        COALESCE(SUM(r.order_net_revenue), 0) AS net_revenue     -- Default to 0 if a kitchen has no delivered revenue
    FROM dbo.kitchens AS k
    LEFT JOIN order_2025_base AS b
        ON k.kitchen_name = b.Kitchen_Clean                      -- Keep all kitchens even if they have 0 orders
    LEFT JOIN delivered_2025_rev AS r
        ON b.Order_Id_Clean = r.Order_Id_Clean
       AND b.Kitchen_Clean  = r.Kitchen_Clean
    GROUP BY
        k.kitchen_name,
        k.opened_date
)

-- Step 4: Compute delivery/cancellation rates, AOV, revenue per trading day, and rank kitchens
SELECT
    kitchen_name,
    opened_date,
    trading_days,
    orders_placed,
    delivered_orders,
    -- Share of placed orders that were delivered (%)
    CAST(
        100.0 * delivered_orders / NULLIF(orders_placed, 0)
        AS DECIMAL(6, 2)
    ) AS delivered_pct,
    -- Share of placed orders that were cancelled (%)
    CAST(
        100.0 * cancelled_orders / NULLIF(orders_placed, 0)
        AS DECIMAL(6, 2)
    ) AS cancelled_pct,
    CAST(ROUND(net_revenue, 0) AS BIGINT) AS net_revenue,        -- Total 2025 net revenue rounded to whole currency units
    -- Average Order Value across delivered orders
    CAST(
        ROUND(net_revenue / NULLIF(delivered_orders, 0), 2)
        AS DECIMAL(12, 2)
    ) AS aov,
    -- Daily run rate normalized by active trading days through 2025-12-18
    CAST(
        ROUND(net_revenue / NULLIF(trading_days, 0), 2)
        AS DECIMAL(12, 2)
    ) AS net_revenue_per_trading_day,
    -- Rank kitchens from highest to lowest net revenue per trading day (ties share rank, no gaps)
    DENSE_RANK() OVER (
        ORDER BY (net_revenue / NULLIF(trading_days, 0)) DESC
    ) AS rank_by_rev_per_trading_day
FROM kitchen_2025_stats
ORDER BY
    rank_by_rev_per_trading_day ASC,
    net_revenue DESC;