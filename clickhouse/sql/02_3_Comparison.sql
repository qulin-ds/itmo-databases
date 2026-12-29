--средняя цена и количество сделок по годам
SELECT
    toYear(sale_date) AS year,
    count() AS transactions,
    round(avg(price), 2) AS avg_price
FROM real_estate.sales_optimized
GROUP BY year
ORDER BY year
SETTINGS use_query_cache=0, use_query_condition_cache=0, log_comment='lab15_1_opt';

--топ 5 самых дорогих городов в каждом регионе
SELECT
    county,
    town,
    count() AS transactions,
    round(avg(price), 2) AS avg_price
FROM real_estate.sales_optimized
GROUP BY county, town
HAVING count() >= 100
ORDER BY county, avg_price DESC
LIMIT 5 BY county
SETTINGS use_query_cache=0, use_query_condition_cache=0, log_comment='lab15_2_opt';

--изменение средней цены за год по городам
WITH yearly_prices AS (
    SELECT
        town,
        toYear(sale_date) AS year,
        avg(price) AS avg_price
    FROM real_estate.sales_optimized
    GROUP BY town, year
),
price_changes AS (
    SELECT
        town,
        year,
        avg_price,
        lag(avg_price) OVER (
            PARTITION BY town
            ORDER BY year
        ) AS previous_price,
        lag(year) OVER (
            PARTITION BY town
            ORDER BY year
        ) AS previous_year
    FROM yearly_prices
)
SELECT
    town,
    year,
    round(avg_price, 2) AS current_price,
    round(previous_price, 2) AS previous_price_value,
    round(
        (avg_price - previous_price)
        / nullIf(previous_price, 0) * 100,
        2
    ) AS change_percent
FROM price_changes
WHERE year = previous_year + 1
ORDER BY town, year
SETTINGS use_query_cache=0, use_query_condition_cache=0, log_comment='lab15_3_opt';

--перцентили цен в Лондоне за 2019 год
SELECT
    count() AS transactions,
    quantileExact(0.5)(price) AS p50,
    quantileExact(0.9)(price) AS p90,
    quantileExact(0.95)(price) AS p95,
    quantileExact(0.99)(price) AS p99
FROM real_estate.sales_optimized
WHERE town = 'LONDON'
    AND sale_date >= '2019-01-01 00:00:00'
    AND sale_date < '2020-01-01 00:00:00'
SETTINGS use_query_cache=0, use_query_condition_cache=0, log_comment='lab15_4_opt';

--количество сделок и средняя цена по регионам и типам жилья
SELECT s.county, p.description AS property,
       sum(s.n) AS transactions, round(sum(s.total) / sum(s.n), 2) AS avg_price
FROM (
    SELECT county, property_type, count() AS n, sum(price) AS total
    FROM real_estate.sales_optimized
    GROUP BY county, property_type
) AS s
INNER JOIN real_estate.property_types AS p ON toString(s.property_type) = p.code
GROUP BY s.county, p.description
ORDER BY s.county, transactions DESC
SETTINGS use_query_cache=0, use_query_condition_cache=0, log_comment='lab15_5_fast';
