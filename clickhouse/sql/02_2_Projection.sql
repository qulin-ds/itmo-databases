/*
--создаем проекцию по регионам и типам жилья
ALTER TABLE real_estate.sales_optimized ADD PROJECTION IF NOT EXISTS by_county_type
(
    SELECT county, property_type, count(), sum(price)
    GROUP BY county, property_type
);

--строим проекцию для уже загруженных данных
ALTER TABLE real_estate.sales_optimized MATERIALIZE PROJECTION by_county_type
SETTINGS mutations_sync=1;
*/

--проверяем использование проекции
EXPLAIN projections=1 SELECT s.county, p.description AS property,
       sum(s.n) AS transactions, round(sum(s.total) / sum(s.n), 2) AS avg_price
FROM (
    SELECT county, property_type, count() AS n, sum(price) AS total
    FROM real_estate.sales_optimized
    GROUP BY county, property_type
) AS s
INNER JOIN real_estate.property_types AS p ON toString(s.property_type) = p.code
GROUP BY s.county, p.description
ORDER BY s.county, transactions DESC;

--замеряем время без проекции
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
SETTINGS use_query_cache=0, use_query_condition_cache=0, log_comment='lab15_5_control', optimize_use_projections=0;

--замеряем время с проекцией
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
