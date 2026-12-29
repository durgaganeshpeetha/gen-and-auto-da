
TRUNCATE TABLE public.superstore_sales;	

CREATE TABLE public.superstore_sales (
	row_id INT,
    order_id VARCHAR(50),
    order_date DATE,
    ship_date DATE,
    ship_mode VARCHAR(50),
    customer_id VARCHAR(50),
    customer_name VARCHAR(100),
    segment VARCHAR(50),
    country_region VARCHAR(100),
    city VARCHAR(100),
    state_province VARCHAR(100),
    postal_code VARCHAR(20),
    region VARCHAR(50),
    product_id VARCHAR(50),
    category VARCHAR(100),
    sub_category VARCHAR(100),
    product_name VARCHAR(255),
    sales NUMERIC(10, 2),
    quantity INT,
    discount NUMERIC(5, 2),
    profit NUMERIC(10, 2)
);
SELECT * FROM public.superstore_sales;
SELECT COUNT(*) AS cloumn_count
FROM information_schema.columns
WHERE table_schema = 'public'
AND table_name = 'superstore_sales';

COPY public.superstore_sales
FROM 'C:\sample_-_superstore.csv'
WITH (FORMAT csv, DELIMITER ',', HEADER, ENCODING 'UTF8');

SELECT COUNT(*) AS total_rows
FROM public.superstore_sales;

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(*) FILTER (WHERE sales IS NULL OR profit IS NULL OR order_date IS NULL) AS missing_key_fields,
    MIN(order_date) AS min_order_date,
    MAX(order_date) AS max_order_date
FROM public.superstore_sales;

SELECT
    ROUND(SUM(sales)::numeric, 2) AS total_sales,
    ROUND(SUM(profit)::numeric, 2) AS total_profit,
    ROUND((SUM(profit) / NULLIF(SUM(sales), 0)) * 100, 2) AS profit_margin_pct,
    SUM(quantity) AS total_units_sold
FROM public.superstore_sales;

SELECT
    region,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(SUM(sales)::numeric, 2) AS total_sales,
    ROUND(SUM(profit)::numeric, 2) AS total_profit,
    ROUND((SUM(profit) / NULLIF(SUM(sales), 0)) * 100, 2) AS profit_margin_pct
FROM public.superstore_sales
GROUP BY region
ORDER BY total_profit DESC;

SELECT
    category,
    sub_category,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(SUM(sales)::numeric, 2) AS total_sales,
    ROUND(SUM(profit)::numeric, 2) AS total_profit,
    ROUND((SUM(profit) / NULLIF(SUM(sales), 0)) * 100, 2) AS profit_margin_pct
FROM public.superstore_sales
GROUP BY category, sub_category
ORDER BY total_sales DESC;

SELECT
    customer_id,
    MAX(order_date) AS most_recent_order,
    COUNT(DISTINCT order_id) AS frequency,
    ROUND(SUM(sales)::numeric, 2) AS monetary_value
FROM public.superstore_sales
GROUP BY customer_id
ORDER BY monetary_value DESC
LIMIT 10;

SELECT
    TO_CHAR(order_date, 'YYYY-MM') AS report_month,
    ROUND(SUM(sales)::numeric, 2) AS monthly_sales,
    ROUND(SUM(SUM(sales)) OVER (ORDER BY TO_CHAR(order_date, 'YYYY-MM'))::numeric, 2)—

WITH monthly_data AS (
    SELECT
        TO_CHAR(order_date, 'YYYY-MM') AS report_month,
        ROUND(SUM(sales)::numeric, 2) AS monthly_sales
    FROM public.superstore_sales
    GROUP BY TO_CHAR(order_date, 'YYYY-MM')
)
SELECT
    report_month,
    monthly_sales,
    ROUND(SUM(monthly_sales) OVER (ORDER BY report_month)::numeric, 2) AS running_total_sales,
    LAG(monthly_sales) OVER (ORDER BY report_month) AS prev_month_sales
FROM monthly_data
ORDER BY report_month;

WITH first_orders AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(order_date))::DATE AS cohort_month
    FROM public.superstore_sales
    GROUP BY customer_id
),
activity AS (
    SELECT DISTINCT
        s.customer_id,
        f.cohort_month,
        DATE_TRUNC('month', s.order_date)::DATE AS activity_month
    FROM public.superstore_sales s
    JOIN first_orders f
        ON s.customer_id = f.customer_id
)
SELECT
    cohort_month,
    activity_month,
    COUNT(DISTINCT customer_id) AS active_customers
FROM activity
GROUP BY cohort_month, activity_month
ORDER BY cohort_month, activity_month;

