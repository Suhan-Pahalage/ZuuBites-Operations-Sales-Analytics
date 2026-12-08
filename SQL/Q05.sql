USE ZUUBites;


-- ============================================================================
-- QUERY 1: SUMMARY COUNTS (Total Win-Back Customers vs. Cannot Text)
-- ============================================================================

-- Step 1: Find regular customers in H1 2025 (3 or more Delivered orders between Jan 1 and June 30, 2025)
WITH h1_delivered AS (
    SELECT
        o.Customer_ID_Clean,
        COUNT(DISTINCT o.Order_Id_Clean) AS h1_delivered_orders, -- Count unique delivered orders in H1
        MAX(o.Order_Placed_Clean) AS last_h1_order_date           -- Track their most recent order date in H1
    FROM dbo.orders1 o
    WHERE o.Customer_ID_Clean IS NOT NULL                        -- Exclude guest/missing customer IDs
      AND o.Status_Clean = 'Delivered'                         -- Only count completed deliveries
      AND o.Order_Placed_Clean >= '2025-01-01T00:00:00'           -- Start of Jan 2025
      AND o.Order_Placed_Clean <  '2025-07-01T00:00:00'           -- Up to June 30, 2025 (before July 1)
    GROUP BY o.Customer_ID_Clean
    HAVING COUNT(DISTINCT o.Order_Id_Clean) >= 3                 -- Keep only customers with 3+ delivered orders
),

-- Step 2: Find all customers who placed ANY order (any status) from July 1, 2025 onward
ordered_since_july1 AS (
    SELECT DISTINCT
        o.Customer_ID_Clean
    FROM dbo.orders o
    WHERE o.Customer_ID_Clean IS NOT NULL
      AND o.Order_Placd_Clean >= '2025-07-01T00:00:00'           -- Any order placed on or after July 1, 2025
),

-- Step 3: Combine H1 regulars, remove those active since July 1, and check if their mobile number is valid for SMS
winback_cohort AS (
    SELECT
        c.Customer_ID_Clean,
        LTRIM(RTRIM(CONCAT(COALESCE(c.First_Name_Clean, ''), ' ', COALESCE(c.Last_Name_Clean, '')))) AS full_name,
        c.Mobile_Clean,
        h.h1_delivered_orders,
        h.last_h1_order_date,
        -- Flag 1 if Mobile_Clean is a valid 10-digit Sri Lankan mobile (starts with 07), otherwise 0
        CASE
            WHEN c.Mobile_Clean IS NOT NULL
             AND LEN(LTRIM(RTRIM(c.Mobile_Clean))) = 10
             AND LTRIM(RTRIM(c.Mobile_Clean)) LIKE '07[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
            THEN 1 ELSE 0
        END AS can_text
    FROM h1_delivered h
    LEFT JOIN ordered_since_july1 s
        ON h.Customer_ID_Clean = s.Customer_ID_Clean             -- Match against post-July 1 activity
    LEFT JOIN dbo.customers c
        ON h.Customer_ID_Clean = c.Customer_ID_Clean             -- Bring in customer name & mobile number
    WHERE s.Customer_ID_Clean IS NULL                            -- Keep ONLY customers with ZERO orders since July 1
)

-- Step 4: Count total lapsed regulars, how many can receive SMS, and how many cannot be texted
SELECT
    COUNT(*) AS total_winback_customers,
    SUM(can_text) AS textable_customers,
    SUM(CASE WHEN can_text = 0 THEN 1 ELSE 0 END) AS cant_text_customers
FROM winback_cohort;


-- ============================================================================
-- QUERY 2: SMS CAMPAIGN EXPORT LIST (Sorted by Most Frequent Customers First)
-- ============================================================================

-- Repeat Step 1: Regular H1 2025 customers (3+ delivered orders)
WITH h1_delivered AS (
    SELECT
        o.Customer_ID_Clean,
        COUNT(DISTINCT o.Order_Id_Clean) AS h1_delivered_orders,
        MAX(o.Order_Placd_Clean) AS last_h1_order_date
    FROM dbo.orders o
    WHERE o.Customer_ID_Clean IS NOT NULL
      AND o.Status_Cleaned = 'Delivered'
      AND o.Order_Placd_Clean >= '2025-01-01T00:00:00'
      AND o.Order_Placd_Clean <  '2025-07-01T00:00:00'
    GROUP BY o.Customer_ID_Clean
    HAVING COUNT(DISTINCT o.Order_Id_Clean) >= 3
),

-- Repeat Step 2: Customers with any order from July 1, 2025 onward
ordered_since_july1 AS (
    SELECT DISTINCT
        o.Customer_ID_Clean
    FROM dbo.orders o
    WHERE o.Customer_ID_Clean IS NOT NULL
      AND o.Order_Placd_Clean >= '2025-07-01T00:00:00'
)

-- Step 3: Format the final campaign table for the outside SMS company
SELECT
    c.Customer_ID_Clean AS customer_id,
    -- Default missing first names to 'Customer' so SMS personalization ("Hi {first_name}") never breaks
    COALESCE(NULLIF(LTRIM(RTRIM(c.First_Name_Clean)), ''), 'Customer') AS first_name,
    LTRIM(RTRIM(CONCAT(COALESCE(c.First_Name_Clean, ''), ' ', COALESCE(c.Last_Name_Clean, '')))) AS full_name,
    -- Output clean 10-digit mobile number if valid; otherwise NULL
    CASE
        WHEN c.Mobile_Clean IS NOT NULL
         AND LEN(LTRIM(RTRIM(c.Mobile_Clean))) = 10
         AND LTRIM(RTRIM(c.Mobile_Clean)) LIKE '07[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
        THEN LTRIM(RTRIM(c.Mobile_Clean))
        ELSE NULL
    END AS sms_mobile_number,
    -- Label each customer as ready for SMS or unreachable
    CASE
        WHEN c.Mobile_Clean IS NOT NULL
         AND LEN(LTRIM(RTRIM(c.Mobile_Clean))) = 10
         AND LTRIM(RTRIM(c.Mobile_Clean)) LIKE '07[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
        THEN 'Ready to Text'
        ELSE 'Cannot Text (Missing/Invalid Mobile)'
    END AS sms_status,
    h.h1_delivered_orders,
    CAST(h.last_h1_order_date AS DATE) AS last_h1_order_date
FROM h1_delivered h
LEFT JOIN ordered_since_july1 s
    ON h.Customer_ID_Clean = s.Customer_ID_Clean
LEFT JOIN dbo.customers c
    ON h.Customer_ID_Clean = c.Customer_ID_Clean
WHERE s.Customer_ID_Clean IS NULL                            -- Exclude anyone who ordered since July 1
ORDER BY
    h.h1_delivered_orders DESC,                              -- Most frequent H1 customers first
    h.last_h1_order_date DESC,                               -- Tie-breaker: most recently active first
    c.Customer_ID_Clean ASC;                                 -- Final tie-breaker: Customer ID