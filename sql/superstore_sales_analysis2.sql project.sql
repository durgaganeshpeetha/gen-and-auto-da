SELECT * FROM public.superstore_sales LIMIT 10;

SELECT
    region,
    category,
    ROUND(SUM(sales)::NUMERIC, 2) AS total_sales,
    ROUND(SUM(profit)::NUMERIC, 2) AS total_profit,
    ROUND(
        CASE
            WHEN SUM(sales) = 0 THEN 0
            ELSE (SUM(profit) / SUM(sales)) * 100
        END::NUMERIC, 2
    ) AS profit_margin_pct,
    CASE
        WHEN SUM(profit) > 0 THEN 'Profitable'
        WHEN SUM(profit) < 0 THEN 'Loss-Making'
        ELSE 'Break-Even'
    END AS profitability_status
FROM public.superstore_sales
GROUP BY region, category
ORDER BY total_profit ASC;

SELECT
    sub_category,
    product_name,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(SUM(sales)::NUMERIC, 2) AS total_sales,
    ROUND(SUM(profit)::NUMERIC, 2) AS total_profit
FROM public.superstore_sales
GROUP BY sub_category, product_name
HAVING SUM(profit) < 0
ORDER BY total_profit ASC;

WITH product_perf AS (
    SELECT
        region,
        product_name,
        ROUND(SUM(sales)::NUMERIC, 2) AS total_sales,
        ROUND(SUM(profit)::NUMERIC, 2) AS total_profit
    FROM public.superstore_sales
    GROUP BY region, product_name
),
ranked_products AS (
    SELECT
        region,
        product_name,
        total_sales,
        total_profit,
        DENSE_RANK() OVER (PARTITION BY region ORDER BY total_profit DESC) AS profit_rank,
        DENSE_RANK() OVER (PARTITION BY region ORDER BY total_profit ASC) AS loss_rank
    FROM product_perf
)
SELECT
    region,
    product_name,
    total_sales,
    total_profit,
    profit_rank,
    loss_rank
FROM ranked_products
WHERE profit_rank <= 3 OR loss_rank <= 3
ORDER BY region, total_profit DESC;





