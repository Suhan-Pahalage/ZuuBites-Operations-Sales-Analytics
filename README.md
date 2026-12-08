# ZuuBites Cloud Kitchen — Operations & Sales Analytics

An end-to-end data analytics project evaluating order operations, delivery SLAs, menu profitability, promotional ROI, and channel strategy across 8 Sri Lankan cloud kitchens (Jan 2024 – Dec 2025).

## Business Problem
ZuuBites previously relied on manual spreadsheet exports across four ordering channels (App, Web, Phone, and Aggregators: TukEats & DashLK). Ahead of 2026 planning, leadership needed a single source of truth to audit data quality, build a relational SQL Server database, and answer 10 strategic operational and growth questions.

## Tech Stack
* **Data Cleaning & ETL:** Microsoft Excel, Power Query
* **Database & Analysis:** SQL Server (T-SQL, CTEs, Window Functions, Joins, Data Validation)
* **Visualization & Reporting:** Excel Pivot Tables, Slicers, Conditional Formatting Heatmaps

## Data Pipeline & Quality Audit
* **Raw to Clean:** Audited `32,737` raw order rows, removing `320` exact duplicates and `6` malformed test records (`TEST-001` to `TEST-006`), standardizing kitchen names, channels, payment methods, and timestamps to produce **`32,411` valid orders**, **`72,313` order lines**, and **`5,600` unique customers**.
* **2025 Baseline Verified:** **`18,305` delivered orders** generating **`Rs. 59,928,441`** in net revenue.

## Key Findings & Recommendations
1. **Kitchen Performance:** **Colombo 03** led total revenue (`Rs. 11.10M`; `Rs. 31,541/trading day`), while the newest kitchen, **Galle** (opened June 2025), ranked **3rd in daily run-rate** (`Rs. 25,174/trading day`) with the highest delivery completion rate (`95.09%`).
2. **Delivery SLA Bottlenecks:** Overall on-time delivery averaged **`69.2%`**, with **Nugegoda** (`59.7%`) and **Kandy** (`64.3%`) requiring immediate operational review.
3. **First-Order Retention Impact:** Customers whose first order arrived on time had a **`70.27%` 60-day repeat rate** (`1,846 / 2,627`), compared to **`52.64%`** (`538 / 1,022`) when late—a **`17.6 percentage-point` retention drop**.
4. **Menu Profit Drivers:** Top gross profit contributors were **Chicken Kottu** (`Rs. 2.15M`), **Chicken Fried Rice** (`Rs. 1.97M`), and **Chicken Biriyani** (`Rs. 1.78M`).
5. **CRM Win-Back Campaign:** Identified **`311` high-frequency H1 customers** (`3+` delivered orders) who churned in H2 (`297` ready for SMS outreach; `14` missing valid mobile numbers).
6. **Kottu Tuesday BOGO ROI:** Weekly Tuesday orders surged **`+136%`** (`42.8` to `101.0` orders/week) and weekly gross profit rose **`+49.6%`** (`Rs. 73,298` to `Rs. 109,645`), offsetting a gross margin dip from `50.7%` to `39.3%`.
7. **Peak Rider Staffing:** Order volume peaks sharply during lunch (**`12:00 PM – 2:00 PM`**, up to `2,130` orders/hr) with a secondary dinner surge starting at **`6:00 PM`**, led by Tuesdays and weekends.
8. **Channel Strategy (App vs. Aggregators):** Aggregator orders had a higher AOV (`Rs. 3,801` vs. `Rs. 3,059` on App) driven by larger baskets (`3.98` vs. `3.11` items), but carried higher discounting (`6.36%` vs. `2.13%`) and zero customer ID visibility—supporting a balanced acquisition vs. direct-retention strategy rather than shifting App users to aggregators.

## Repository Structure
* `sql/` — SQL Server schema loading, validation (`Q01`), and analytical queries (`Q02`–`Q07`, `Q10`)
* `ZuuBites.xlsx` — Data quality scorecard, cleaning log, pivot analyses, and interactive operations dashboard
* `Q10_memo.pdf` — Executive strategy memo to the Head of Growth
