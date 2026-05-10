-- ============================================================
-- Quantium Store Trial Analysis - PostgreSQL
-- Trial stores: 77, 86, 88
-- No function version
-- ============================================================

-- ============================================================
-- 1. Add YEARMONTH column to qvi_data
-- ============================================================

ALTER TABLE qvi_data
ADD COLUMN IF NOT EXISTS yearmonth INT;

UPDATE qvi_data
SET yearmonth = TO_CHAR("date", 'YYYYMM')::INT;


-- ============================================================
-- 2. Create monthly store metrics
-- ============================================================

DROP TABLE IF EXISTS monthly_store_metrics;

CREATE TABLE monthly_store_metrics AS
SELECT
    store_nbr,
    yearmonth,
    SUM(tot_sales) AS total_sales,
    COUNT(DISTINCT lylty_card_nbr) AS total_customers,
    COUNT(DISTINCT txn_id) AS total_transactions,
    COUNT(DISTINCT txn_id)::NUMERIC / COUNT(DISTINCT lylty_card_nbr) AS transactions_per_customer,
    SUM(tot_sales)::NUMERIC / COUNT(DISTINCT lylty_card_nbr) AS sales_per_customer
FROM qvi_data
GROUP BY
    store_nbr,
    yearmonth;


-- ============================================================
-- 3. Find best control store for trial store 77
-- ============================================================

WITH trial_store AS (
    SELECT 
        yearmonth,
        total_sales,
        total_customers,
        transactions_per_customer,
        sales_per_customer
    FROM monthly_store_metrics
    WHERE store_nbr = 77
      AND yearmonth < 201902
),

control_candidates AS (
    SELECT
        m.store_nbr AS control_store,
        CORR(t.total_sales, m.total_sales) AS sales_corr,
        CORR(t.total_customers, m.total_customers) AS customers_corr,
        CORR(t.transactions_per_customer, m.transactions_per_customer) AS txn_per_customer_corr,
        CORR(t.sales_per_customer, m.sales_per_customer) AS sales_per_customer_corr
    FROM monthly_store_metrics m
    JOIN trial_store t
        ON m.yearmonth = t.yearmonth
    WHERE m.store_nbr NOT IN (77, 86, 88)
      AND m.yearmonth < 201902
    GROUP BY m.store_nbr
)

SELECT
    77 AS trial_store,
    control_store,
    sales_corr,
    customers_corr,
    txn_per_customer_corr,
    sales_per_customer_corr,
    (
        sales_corr +
        customers_corr +
        txn_per_customer_corr +
        sales_per_customer_corr
    ) / 4 AS average_similarity_score
FROM control_candidates
ORDER BY average_similarity_score DESC
LIMIT 10;


-- ============================================================
-- 4. Find best control store for trial store 86
-- ============================================================

WITH trial_store AS (
    SELECT 
        yearmonth,
        total_sales,
        total_customers,
        transactions_per_customer,
        sales_per_customer
    FROM monthly_store_metrics
    WHERE store_nbr = 86
      AND yearmonth < 201902
),

control_candidates AS (
    SELECT
        m.store_nbr AS control_store,
        CORR(t.total_sales, m.total_sales) AS sales_corr,
        CORR(t.total_customers, m.total_customers) AS customers_corr,
        CORR(t.transactions_per_customer, m.transactions_per_customer) AS txn_per_customer_corr,
        CORR(t.sales_per_customer, m.sales_per_customer) AS sales_per_customer_corr
    FROM monthly_store_metrics m
    JOIN trial_store t
        ON m.yearmonth = t.yearmonth
    WHERE m.store_nbr NOT IN (77, 86, 88)
      AND m.yearmonth < 201902
    GROUP BY m.store_nbr
)

SELECT
    86 AS trial_store,
    control_store,
    sales_corr,
    customers_corr,
    txn_per_customer_corr,
    sales_per_customer_corr,
    (
        sales_corr +
        customers_corr +
        txn_per_customer_corr +
        sales_per_customer_corr
    ) / 4 AS average_similarity_score
FROM control_candidates
ORDER BY average_similarity_score DESC
LIMIT 10;


-- ============================================================
-- 5. Find best control store for trial store 88
-- ============================================================

WITH trial_store AS (
    SELECT 
        yearmonth,
        total_sales,
        total_customers,
        transactions_per_customer,
        sales_per_customer
    FROM monthly_store_metrics
    WHERE store_nbr = 88
      AND yearmonth < 201902
),

control_candidates AS (
    SELECT
        m.store_nbr AS control_store,
        CORR(t.total_sales, m.total_sales) AS sales_corr,
        CORR(t.total_customers, m.total_customers) AS customers_corr,
        CORR(t.transactions_per_customer, m.transactions_per_customer) AS txn_per_customer_corr,
        CORR(t.sales_per_customer, m.sales_per_customer) AS sales_per_customer_corr
    FROM monthly_store_metrics m
    JOIN trial_store t
        ON m.yearmonth = t.yearmonth
    WHERE m.store_nbr NOT IN (77, 86, 88)
      AND m.yearmonth < 201902
    GROUP BY m.store_nbr
)

SELECT
    88 AS trial_store,
    control_store,
    sales_corr,
    customers_corr,
    txn_per_customer_corr,
    sales_per_customer_corr,
    (
        sales_corr +
        customers_corr +
        txn_per_customer_corr +
        sales_per_customer_corr
    ) / 4 AS average_similarity_score
FROM control_candidates
ORDER BY average_similarity_score DESC
LIMIT 10;


-- ============================================================
-- 6. Create trial-control pairs
-- IMPORTANT:
-- Replace the control_store numbers below with the ones you selected
-- from the correlation outputs above.
-- ============================================================

DROP TABLE IF EXISTS trial_control_pairs;

CREATE TABLE trial_control_pairs (
    trial_store INT,
    control_store INT
);

-- Replace these if your correlation output selected different stores.
INSERT INTO trial_control_pairs VALUES
(77, 233),
(86, 155),
(88, 237);


-- ============================================================
-- 7. Create final trial results table
-- This uses scaled control sales/customers for fairer comparison
-- ============================================================

DROP TABLE IF EXISTS final_trial_results;

CREATE TABLE final_trial_results AS
WITH scaling_factors AS (
    SELECT
        p.trial_store,
        p.control_store,

        SUM(trial.total_sales) / SUM(control.total_sales) AS sales_scaling_factor,
        SUM(trial.total_customers)::NUMERIC / SUM(control.total_customers) AS customer_scaling_factor

    FROM trial_control_pairs p

    JOIN monthly_store_metrics trial
        ON trial.store_nbr = p.trial_store

    JOIN monthly_store_metrics control
        ON control.store_nbr = p.control_store
       AND control.yearmonth = trial.yearmonth

    WHERE trial.yearmonth < 201902

    GROUP BY
        p.trial_store,
        p.control_store
)

SELECT
    p.trial_store,
    p.control_store,
    trial.yearmonth,

    ROUND(trial.total_sales, 2) AS trial_sales,
    ROUND(control.total_sales * sf.sales_scaling_factor, 2) AS scaled_control_sales,
    ROUND(trial.total_sales - control.total_sales * sf.sales_scaling_factor, 2) AS sales_difference,

    ROUND(trial.total_customers, 2) AS trial_customers,
    ROUND(control.total_customers * sf.customer_scaling_factor, 2) AS scaled_control_customers,
    ROUND(trial.total_customers - control.total_customers * sf.customer_scaling_factor, 2) AS customer_difference,

    ROUND(trial.transactions_per_customer, 3) AS trial_txn_per_customer,
    ROUND(control.transactions_per_customer, 3) AS control_txn_per_customer,
    ROUND(trial.transactions_per_customer - control.transactions_per_customer, 3) AS txn_per_customer_difference,

    ROUND(trial.sales_per_customer, 2) AS trial_sales_per_customer,
    ROUND(control.sales_per_customer, 2) AS control_sales_per_customer,
    ROUND(trial.sales_per_customer - control.sales_per_customer, 2) AS sales_per_customer_difference

FROM trial_control_pairs p

JOIN scaling_factors sf
    ON sf.trial_store = p.trial_store
   AND sf.control_store = p.control_store

JOIN monthly_store_metrics trial
    ON trial.store_nbr = p.trial_store

JOIN monthly_store_metrics control
    ON control.store_nbr = p.control_store
   AND control.yearmonth = trial.yearmonth

WHERE trial.yearmonth BETWEEN 201902 AND 201904

ORDER BY
    p.trial_store,
    trial.yearmonth;


-- ============================================================
-- 8. View final month-by-month results
-- ============================================================

SELECT *
FROM final_trial_results;


-- ============================================================
-- 9. Final summary for report
-- ============================================================

SELECT
    trial_store,
    control_store,

    ROUND(SUM(trial_sales), 2) AS total_trial_sales,
    ROUND(SUM(scaled_control_sales), 2) AS total_scaled_control_sales,
    ROUND(SUM(sales_difference), 2) AS total_sales_difference,

    ROUND(SUM(trial_customers), 2) AS total_trial_customers,
    ROUND(SUM(scaled_control_customers), 2) AS total_scaled_control_customers,
    ROUND(SUM(customer_difference), 2) AS total_customer_difference,

    ROUND(AVG(trial_txn_per_customer), 3) AS avg_trial_txn_per_customer,
    ROUND(AVG(control_txn_per_customer), 3) AS avg_control_txn_per_customer,
    ROUND(AVG(txn_per_customer_difference), 3) AS avg_txn_per_customer_difference,

    ROUND(AVG(trial_sales_per_customer), 2) AS avg_trial_sales_per_customer,
    ROUND(AVG(control_sales_per_customer), 2) AS avg_control_sales_per_customer,
    ROUND(AVG(sales_per_customer_difference), 2) AS avg_sales_per_customer_difference

FROM final_trial_results
GROUP BY
    trial_store,
    control_store
ORDER BY
    trial_store;


-- ============================================================
-- 10. Optional: export final trial results from psql
-- Change the file path if needed.
-- ============================================================

-- \copy final_trial_results TO 'C:/Users/tasee/Downloads/final_trial_results.csv' WITH (FORMAT csv, HEADER true);
