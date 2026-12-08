USE ZUUBites;
GO

-- ============================================================================
-- 1. Schema Inspection: Check all columns in dbo.orders1
-- Purpose: Verify whether any hidden aggregator commission, platform fee, or
--          take-rate columns exist alongside Delivery_Fee_Clean.
-- ============================================================================
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'orders1';
GO

-- ============================================================================
-- 2. Channel-Level Profitability, Customer Ownership & SLA Analysis (2025)
-- Purpose: Compare App, Aggregator, Web, and Phone across delivered orders,
--          identified customers, net AOV, discounting, gross profit, and SLA.
-- ============================================================================

-- Step 1: Roll item-level data up to one row per delivered 2025 order so
-- order-level counts, averages, and SLA rates are never double-counted.
WITH order_metrics AS (
    SELECT
        o.Order_ID_Clean,
        o.Customer_ID_Clean,
        o.Channel_Clean,
        YEAR(o.Order_Placed_Clean) AS order_year,
        o.Status_Clean,
        -- Standardize NULL discounts to 0 so un-discounted orders calculate cleanly
        COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0) AS discount_rate,
        -- Flag 1 if delivered within Promised_Mins_Clean (measured in seconds), else 0
        CASE
            WHEN DATEDIFF(SECOND, o.Order_Placed_Clean, o.Deliveed_At_Clean) <= (o.Promised_Mins_Clean * 60)
            THEN 1 ELSE 0
        END AS is_on_time,
        -- Total pre-discount item value for the order
        SUM(CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4)) * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))) AS gross_revenue,
        -- Total post-discount net revenue for the order
        SUM(CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4)) * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
            * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0))) AS net_revenue,
        -- Total ingredient/food cost (COGS) across all items in the order
        SUM(CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4)) * CAST(m.unit_cost AS DECIMAL(18, 4))) AS food_cost
    FROM dbo.orders1 AS o
    JOIN dbo.order_items AS oi
        ON o.Order_ID_Clean = oi.Order_ID
    JOIN dbo.menu_items AS m
        ON oi.Item_Code_Clean = m.item_code
    -- Restrict to delivered orders placed in calendar year 2025
    WHERE o.Status_Clean = 'Delivered'
      AND YEAR(o.Order_Placed_Clean) = 2025
    GROUP BY
        o.Order_ID_Clean,
        o.Customer_ID_Clean,
        o.Channel_Clean,
        YEAR(o.Order_Placed_Clean),
        o.Status_Clean,
        COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0),
        CASE
            WHEN DATEDIFF(SECOND, o.Order_Placed_Clean, o.Deliveed_At_Clean) <= (o.Promised_Mins_Clean * 60)
            THEN 1 ELSE 0
        END
)
-- Step 2: Aggregate order-level metrics up to each channel for executive comparison.
SELECT
    Channel_Clean,
    -- Total delivered orders in 2025
    COUNT(*) AS delivered_orders,
    -- Distinct identified customers (reveals 0 owned IDs on Aggregator orders)
    COUNT(DISTINCT Customer_ID_Clean) AS unique_customers,
    -- Average repeat orders per identified customer (NULLIF avoids division by zero)
    CAST(1.0 * COUNT(*) / NULLIF(COUNT(DISTINCT Customer_ID_Clean), 0) AS DECIMAL(6, 2)) AS orders_per_customer,
    -- Average net order value after discounts (Net AOV in Rs.)
    CAST(AVG(net_revenue) AS DECIMAL(10, 2)) AS aov_net_rs,
    -- Average order discount percentage
    CAST(AVG(discount_rate) * 100 AS DECIMAL(6, 2)) AS avg_discount_pct,
    -- Total 2025 net revenue (Rs.)
    CAST(SUM(net_revenue) AS DECIMAL(14, 2)) AS total_net_revenue,
    -- Total 2025 gross profit before unmodeled platform commissions (Net Revenue - Food Cost)
    CAST(SUM(net_revenue - food_cost) AS DECIMAL(14, 2)) AS total_gross_profit,
    -- Average gross profit earned per delivered order (Rs.)
    CAST(AVG(net_revenue - food_cost) AS DECIMAL(10, 2)) AS gross_profit_per_order,
    -- Channel gross margin percentage (Total Gross Profit / Total Net Revenue)
    CAST(100.0 * SUM(net_revenue - food_cost) / NULLIF(SUM(net_revenue), 0) AS DECIMAL(6, 2)) AS gross_margin_pct,
    -- On-time delivery SLA percentage
    CAST(100.0 * AVG(CAST(is_on_time AS DECIMAL(6, 4))) AS DECIMAL(6, 2)) AS on_time_pct
FROM order_metrics
GROUP BY Channel_Clean
ORDER BY delivered_orders DESC;


-- ============================================================================
-- Q10 Supporting Query: Basket Size vs. Unit Price Driver by Channel (2025)
-- Purpose: Test whether higher Aggregator net AOV comes from ordering more
--          items per order or from higher unit prices / pricier items than App.
-- ============================================================================

-- Step 1: Roll line items up to one row per delivered 2025 order so order-level
-- averages (items/order and AOV) are not inflated by multi-item rows.
WITH order_basket AS (
    SELECT
        o.Order_ID_Clean,
        o.Channel_Clean,
        -- Total quantity of items ordered in a single order
        SUM(CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))) AS total_items_in_order,
        -- Pre-discount order value across all items in the order
        SUM(CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4)) * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))) AS gross_order_value,
        -- Post-discount order value using order-level Discount_Clean (defaulting NULL to 0)
        SUM(CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4)) * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
            * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0))) AS net_order_value
    FROM dbo.orders1 AS o
    JOIN dbo.order_items AS oi
        ON o.Order_ID_Clean = oi.Order_ID
    -- Restrict to delivered orders placed in calendar year 2025
    WHERE o.Status_Clean = 'Delivered'
      AND YEAR(o.Order_Placed_Clean) = 2025
    GROUP BY
        o.Order_ID_Clean,
        o.Channel_Clean
)
-- Step 2: Aggregate order-level basket metrics up to each channel for comparison.
SELECT
    Channel_Clean,
    COUNT(*) AS delivered_orders,
    -- Average number of items per delivered order in this channel
    CAST(AVG(total_items_in_order) AS DECIMAL(8, 2)) AS avg_items_per_order,
    -- Unit-weighted average item price (total gross revenue divided by total units sold)
    CAST(SUM(gross_order_value) / NULLIF(SUM(total_items_in_order), 0) AS DECIMAL(10, 2)) AS weighted_avg_unit_price_rs,
    -- Average gross order value before order discounts
    CAST(AVG(gross_order_value) AS DECIMAL(10, 2)) AS aov_gross_rs,
    -- Average net order value after order discounts (Net AOV)
    CAST(AVG(net_order_value) AS DECIMAL(10, 2)) AS aov_net_rs
FROM order_basket
GROUP BY Channel_Clean
ORDER BY aov_net_rs DESC;