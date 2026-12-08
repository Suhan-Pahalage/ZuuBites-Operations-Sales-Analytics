USE ZUUBites;


-- ============================================================================
-- Q6: MONTHLY DELIVERED NET REVENUE (JAN 2024 - DEC 2025)
-- Includes MoM Change, YoY Change, and 3-Month Moving Average
-- ============================================================================

-- Step 1: Generate a continuous 24-month calendar spine (Jan 2024 through Dec 2025)
-- so every month appears even if a month has zero delivered orders
WITH months_spine AS (
    SELECT
        CAST('2024-01-01' AS DATE) AS month_start,
        1 AS month_idx
    UNION ALL
    SELECT
        DATEADD(MONTH, 1, month_start),
        month_idx + 1
    FROM months_spine
    WHERE month_start < '2025-12-01'
),

-- Step 2: Calculate delivered net revenue per order, then roll up by calendar month
monthly_delivered_rev AS (
    SELECT
        DATEFROMPARTS(YEAR(o.Order_Placed_Clean), MONTH(o.Order_Placed_Clean), 1) AS month_start,
        SUM(
            CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
            * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
            * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0))
        ) AS net_revenue
    FROM dbo.orders1 AS o
    JOIN dbo.order_items oi
        ON o.Order_ID_Clean = oi.Order_ID                        -- Match order header to line items
    WHERE o.Status_Clean = 'Delivered'                         -- Only Delivered orders count toward net revenue
      AND o.Order_Placed_Clean >= '2024-01-01T00:00:00'           -- Start of Jan 2024
      AND o.Order_Placed_Clean <  '2025-12-19T00:00:00'           -- Through end of Dec 2025(Data until Dec 18, 2025)
    GROUP BY
        DATEFROMPARTS(YEAR(o.Order_Placed_Clean), MONTH(o.Order_Placed_Clean), 1)
),

-- Step 3: Left join actual revenue onto the 24-month spine
monthly_series AS (
    SELECT
        m.month_idx,
        m.month_start,
        FORMAT(m.month_start, 'yyyy-MM') AS year_month,
        YEAR(m.month_start) AS yr,
        MONTH(m.month_start) AS mo,
        COALESCE(r.net_revenue, 0) AS net_revenue
    FROM months_spine m
    LEFT JOIN monthly_delivered_rev r
        ON m.month_start = r.month_start
)

-- Step 4: Compute MoM change, YoY change (same month prior year), and 3-month moving average
SELECT
    year_month,
    CAST(ROUND(net_revenue, 0) AS BIGINT) AS net_revenue,
    -- Month-over-Month (MoM) rupee change vs. immediately preceding month
    CAST(ROUND(
        net_revenue - LAG(net_revenue, 1) OVER (ORDER BY month_start ASC),
        0
    ) AS BIGINT) AS mom_change_rs,
    -- Month-over-Month (MoM) % change
    CAST(
        100.0 * (net_revenue - LAG(net_revenue, 1) OVER (ORDER BY month_start ASC))
        / NULLIF(LAG(net_revenue, 1) OVER (ORDER BY month_start ASC), 0)
        AS DECIMAL(7, 2)
    ) AS mom_change_pct,
    -- Year-over-Year (YoY) rupee change vs. same month in 2024 (LAG 12 months)
    CAST(ROUND(
        net_revenue - LAG(net_revenue, 12) OVER (ORDER BY month_start ASC),
        0
    ) AS BIGINT) AS yoy_change_rs,
    -- Year-over-Year (YoY) % change vs. same month in 2024
    CAST(
        100.0 * (net_revenue - LAG(net_revenue, 12) OVER (ORDER BY month_start ASC))
        / NULLIF(LAG(net_revenue, 12) OVER (ORDER BY month_start ASC), 0)
        AS DECIMAL(7, 2)
    ) AS yoy_change_pct,
    -- 3-Month Moving Average (current month + prior 2 months)
    CAST(ROUND(
        AVG(net_revenue) OVER (
            ORDER BY month_start ASC
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS DECIMAL(14, 2)) AS moving_avg_3m
FROM monthly_series
ORDER BY
    month_start ASC
OPTION (MAXRECURSION 30);