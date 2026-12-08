USE ZUUBites;
GO
SELECT * FROM dbo.orders1;
-- ============================================================================
-- Q3: 2025 DELIVERY PROMISE (On-Time % & QoQ Percentage-Point Change)
-- ============================================================================

-- Step 1: Group 2025 delivered orders by kitchen and calendar quarter, and count on-time deliveries
WITH kitchen_quarter_sla AS (
    SELECT
        o.Kitchen_Clean,
        DATEPART(QUARTER, o.Order_Placed_Clean) AS qtr_num,       -- Numeric quarter (1, 2, 3, 4) for chronological sorting
        CONCAT('Q', DATEPART(QUARTER, o.Order_Placed_Clean)) AS quarter_2025, -- Display label ('Q1', 'Q2', 'Q3', 'Q4')
        COUNT(*) AS delivered_orders,                            -- Total delivered orders in that kitchen & quarter
        -- Count an order as on-time if elapsed seconds from order placement to delivery <= promised seconds
        SUM(CASE
            WHEN DATEDIFF(SECOND, o.Order_Placed_Clean, o.Deliveed_At_Clean) <= (o.Promised_Mins_Clean * 60)
            THEN 1 ELSE 0
        END) AS on_time_orders,
        -- Calculate On-Time % = (On-Time Orders / Delivered Orders) * 100
        CAST(
            100.0 * SUM(CASE
                WHEN DATEDIFF(SECOND, o.Order_Placed_Clean, o.Deliveed_At_Clean) <= (o.Promised_Mins_Clean * 60)
                THEN 1 ELSE 0
            END) / NULLIF(COUNT(*), 0)
            AS DECIMAL(6, 2)
        ) AS on_time_pct
    FROM dbo.orders1 AS o
    WHERE o.Status_Clean = 'Delivered'                         -- Only completed deliveries have delivery timestamps
      AND o.Order_Placed_Clean >= '2025-01-01T00:00:00'           -- Start of 2025
      AND o.Order_Placed_Clean <  '2025-12-19T00:00:00'           -- End of 2025 (Data until Dec 18, 2025)
      AND o.Deliveed_At_Clean IS NOT NULL                     -- Exclude rows missing actual delivery timestamp
      AND o.Promised_Mins_Clean IS NOT NULL                      -- Exclude rows missing promised delivery minutes
    GROUP BY
        o.Kitchen_Clean,
        DATEPART(QUARTER, o.Order_Placed_Clean)
)

-- Step 2: Compare each quarter's on-time % to the prior quarter within the same kitchen
SELECT
    Kitchen_Clean,
    quarter_2025,
    delivered_orders,
    on_time_orders,
    on_time_pct,
    -- Subtract previous quarter's on_time_pct (via LAG) to get Quarter-over-Quarter change in percentage points
    -- Returns NULL for Q1 because there is no prior 2025 quarter inside each kitchen partition
    CAST(
        on_time_pct - LAG(on_time_pct) OVER (
            PARTITION BY Kitchen_Clean                           -- Restart comparison separately for each kitchen
            ORDER BY qtr_num ASC                                 -- Order quarters Q1 -> Q2 -> Q3 -> Q4
        )
        AS DECIMAL(6, 2)
    ) AS qoq_change_pp
FROM kitchen_quarter_sla
ORDER BY
    Kitchen_Clean ASC,
    qtr_num ASC;