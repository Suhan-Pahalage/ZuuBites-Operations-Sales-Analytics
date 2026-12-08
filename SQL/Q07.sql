
USE ZUUBites;
-- ============================================================================
-- Q7: DOES A BAD FIRST ORDER COST US THE CUSTOMER? (60-Day Repeat Analysis)
-- ============================================================================

-- Step 1: Rank all DELIVERED orders chronologically for each customer who signed up >= Jan 1, 2024
WITH customer_delivered_orders AS (
    SELECT
        c.Customer_ID_Clean,
        c.Signup_Date_Clean,
        o.Order_ID_Clean,
        o.Order_Placed_Clean,
        o.Deliveed_At_Clean,
        o.Promised_Mins_Clean,
        -- Classify each delivered order as On Time vs. Late using exact second-level SLA comparison
        CASE
            WHEN DATEDIFF(SECOND, o.Order_Placed_Clean, o.Deliveed_At_Clean) <= (o.Promised_Mins_Clean * 60)
            THEN 'On Time'
            ELSE 'Late'
        END AS sla_status,
        -- Number each customer's delivered orders chronologically (1 = first delivered order, 2 = second, etc.)
        ROW_NUMBER() OVER (
            PARTITION BY c.Customer_ID_Clean
            ORDER BY o.Order_Placed_Clean ASC, o.Order_ID_Clean ASC
        ) AS delivered_order_seq
    FROM dbo.customers AS c
    JOIN dbo.orders1 AS o
        ON c.Customer_ID_Clean = o.Customer_ID_Clean
    WHERE c.Signup_Date_Clean >= '2024-01-01'                     -- Customers who signed up from 1 Jan 2024 onwards
      AND o.Status_Clean = 'Delivered'                         -- Only delivered orders count
      AND o.Order_Placed_Clean IS NOT NULL
      AND o.Deliveed_At_Clean IS NOT NULL
      AND o.Promised_Mins_Clean IS NOT NULL
),

-- Step 2: Isolate each customer's 1st delivered order and filter out orders placed on/after 1 Oct 2025
first_delivered_cohort AS (
    SELECT
        Customer_ID_Clean,
        Order_ID_Clean AS first_order_id,
        Order_Placed_Clean AS first_order_placed,
        Deliveed_At_Clean AS first_order_delivered,
        sla_status AS first_order_status
    FROM customer_delivered_orders
    WHERE delivered_order_seq = 1                                -- Keep only their 1st delivered order
      AND Order_Placed_Clean < '2025-10-01T00:00:00'              -- Leave out first delivered orders on/after 1 Oct 2025
),

-- Step 3: Check whether each cohort customer placed a 2nd delivered order within 60 days
cohort_repeat_check AS (
    SELECT
        f.Customer_ID_Clean,
        f.first_order_status,
        -- Flag 1 if a 2nd delivered order occurred within 60 days (<= 60 * 86400 seconds) of the 1st order
        CASE
            WHEN d2.Order_Id_Clean IS NOT NULL
             AND DATEDIFF(SECOND, f.first_order_placed, d2.Order_Placed_Clean) <= (60 * 86400)
            THEN 1 ELSE 0
        END AS repeated_within_60d
    FROM first_delivered_cohort f
    LEFT JOIN customer_delivered_orders d2
        ON f.Customer_ID_Clean = d2.Customer_ID_Clean
       AND d2.delivered_order_seq = 2                            -- Match against their very next (2nd) delivered order
)

-- Step 4: Compare cohort size, 60-day repeaters, and 60-day repeat % between Late vs. On Time first orders
SELECT
    first_order_status,
    COUNT(*) AS customers_in_group,
    SUM(repeated_within_60d) AS repeated_within_60d_customers,
    CAST(
        100.0 * SUM(repeated_within_60d) / NULLIF(COUNT(*), 0)
        AS DECIMAL(6, 2)
    ) AS repeat_60d_pct
FROM cohort_repeat_check
GROUP BY
    first_order_status
ORDER BY
    first_order_status DESC;