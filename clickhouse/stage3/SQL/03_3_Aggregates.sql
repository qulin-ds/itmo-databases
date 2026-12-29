--храним уникальные сделки и границы цен по дням и городам
CREATE TABLE IF NOT EXISTS real_estate.sales_day_states
(
    day Date,
    town LowCardinality(String),
    ids AggregateFunction(uniqExact, UUID),
    low SimpleAggregateFunction(min, UInt32),
    high SimpleAggregateFunction(max, UInt32)
)
ENGINE = AggregatingMergeTree ORDER BY (day, town);

--обновляем сводку при каждой записи блока
CREATE MATERIALIZED VIEW IF NOT EXISTS real_estate.sales_day_mv
TO real_estate.sales_day_states AS
SELECT toDate(sale_date) AS day, town, uniqExactState(transaction_id) AS ids,
       min(price) AS low, max(price) AS high
FROM real_estate.sales_stream
GROUP BY day, town;

--объединяем состояния из разных кусков
CREATE VIEW IF NOT EXISTS real_estate.sales_day_live AS
SELECT day, town, uniqExactMerge(ids) AS deals, min(low) AS min_price, max(high) AS max_price
FROM real_estate.sales_day_states GROUP BY day, town;

--раз в минуту сохраняем готовые числа для быстрого чтения
CREATE MATERIALIZED VIEW IF NOT EXISTS real_estate.sales_day_fast
REFRESH EVERY 1 MINUTE ENGINE = MergeTree ORDER BY (day, town)
AS SELECT * FROM real_estate.sales_day_live;

--смотрим сводку сразу после вставки
SELECT * FROM real_estate.sales_day_live ORDER BY day DESC, town;

--читаем готовый результат без объединения UUID
SELECT * FROM real_estate.sales_day_fast ORDER BY day DESC, town;

--проверяем когда обновилась сводка
SELECT status, last_success_time, next_refresh_time, exception
FROM system.view_refreshes WHERE database='real_estate' AND view='sales_day_fast';
