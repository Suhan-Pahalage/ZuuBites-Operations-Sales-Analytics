USE ZUUBites;
GO
SELECT * FROM orders1;
-- ============================================================================
-- Q4 PART (a): TOP 3 ITEMS PER CATEGORY BY 2025 GROSS PROFIT
-- ============================================================================

-- Step 1: Aggregate 2025 units, net revenue, and gross profit per menu item on Delivered orders
WITH item_2025_perf AS (
    SELECT
        COALESCE(m.category, 'Uncategorized') AS category,       -- Group items by menu category
        m.item_code,
        m.item_name,
        -- Total delivered units sold in 2025
        SUM(CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))) AS units,
        -- Net Revenue = Qty * Unit Price * (1 - Order Discount Rate), excluding delivery fees
        SUM(
            CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
            * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
            * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0))
        ) AS net_revenue,
        -- Gross Profit = Net Revenue - (Qty * Menu Unit Cost)
        SUM(
            (
                CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
                * CAST(oi.Unit_Price_Clean AS DECIMAL(18, 4))
                * (1 - COALESCE(CAST(o.Discount_Clean AS DECIMAL(18, 6)), 0))
            )
            - (
                CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
                * CAST(m.unit_cost AS DECIMAL(18, 4))
            )
        ) AS gross_profit
    FROM dbo.orders1 AS  o
    JOIN dbo.order_items AS oi
        ON o.Order_ID_Clean = oi.Order_ID                        -- Join order headers to order line items
    JOIN dbo.menu_items AS m
        ON oi.Item_Code_Clean = m.item_code                      -- Join line items to menu master for category & unit_cost
    WHERE o.Status_Clean = 'Delivered'                         -- Count only Delivered orders
      AND o.Order_Placed_Clean >= '2025-01-01T00:00:00'           -- Start of 2025
      AND o.Order_Placed_Clean <  '2025-12-19T00:00:00'           -- End of 2025 (Data until Dec 18, 2025)
    GROUP BY
        COALESCE(m.category, 'Uncategorized'),
        m.item_code,
        m.item_name
),

-- Step 2: Calculate Margin %, Share of Category Gross Profit %, and rank items within each category
ranked_category_items AS (
    SELECT
        category,
        item_code,
        item_name,
        units,
        net_revenue,
        gross_profit,
        -- Margin % = (Gross Profit / Net Revenue) * 100 (NULLIF avoids divide-by-zero on free/BOGO items)
        CAST(100.0 * gross_profit / NULLIF(net_revenue, 0) AS DECIMAL(7, 2)) AS margin_pct,
        -- Share of Category GP % = Item Gross Profit / Total Gross Profit of its entire category * 100
        CAST(
            100.0 * gross_profit / NULLIF(SUM(gross_profit) OVER (PARTITION BY category), 0)
            AS DECIMAL(7, 2)
        ) AS share_of_category_gp_pct,
        -- Rank items within each category from highest to lowest gross profit
        DENSE_RANK() OVER (
            PARTITION BY category
            ORDER BY gross_profit DESC
        ) AS gp_rank_in_category
    FROM item_2025_perf
)

-- Step 3: Return only the top 3 gross-profit items per category
SELECT
    category,
    gp_rank_in_category,
    item_code,
    item_name,
    CAST(ROUND(units, 0) AS BIGINT) AS units,
    CAST(ROUND(net_revenue, 2) AS DECIMAL(14, 2)) AS net_revenue,
    CAST(ROUND(gross_profit, 2) AS DECIMAL(14, 2)) AS gross_profit,
    margin_pct,
    share_of_category_gp_pct
FROM ranked_category_items
WHERE gp_rank_in_category <= 3       -- Keep top 3 ranked items per category
ORDER BY
    category ASC,
    gp_rank_in_category ASC,
    gross_profit DESC;


-- ============================================================================
-- Q4 PART (b): MENU ITEMS THAT DID NOT SELL AT ALL IN 2025
-- ============================================================================

-- Step 1: Start from full menu_items table and sum 2025 delivered units per item
WITH menu_2025_activity AS (
    SELECT
        m.item_code,
        m.item_name,
        COALESCE(m.category, 'Uncategorized') AS category,
        m.current_price,
        m.unit_cost,
        -- Sum delivered units in 2025; items with no matching 2025 delivered orders evaluate to 0
        COALESCE(SUM(CASE
            WHEN o.Status_Clean = 'Delivered' THEN CAST(oi.Qty_Clean_Positive AS DECIMAL(18, 4))
            ELSE 0
        END), 0) AS delivered_units_2025
    FROM dbo.menu_items AS m
    LEFT JOIN dbo.order_items AS oi
        ON m.item_code = oi.Item_Code_Clean                      -- LEFT JOIN keeps items never ordered
    LEFT JOIN dbo.orders1 AS o
        ON oi.Order_ID = o.Order_ID_Clean
       AND o.Order_Placed_Clean >= '2025-01-01T00:00:00'           -- Date filter stays inside ON so unsold items aren't dropped
       AND o.Order_Placed_Clean <  '2025-12-19T00:00:00'
    GROUP BY
        m.item_code,
        m.item_name,
        COALESCE(m.category, 'Uncategorized'),
        m.current_price,
        m.unit_cost
)

-- Step 2: Filter to menu items with zero delivered units in 2025
SELECT
    item_code,
    item_name,
    category,
    current_price,
    unit_cost
FROM menu_2025_activity
WHERE delivered_units_2025 = 0                                   -- Items with zero 2025 delivered sales
ORDER BY
    category ASC,
    item_name ASC;