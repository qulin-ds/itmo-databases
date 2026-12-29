--запуск из папки generator командой python3 stream.py --seconds 15
--создаем таблицу для потока
CREATE TABLE IF NOT EXISTS real_estate.sales_stream
(
    transaction_id UUID,
    price UInt32,
    sale_date DateTime('UTC'),
    postcode String,
    property_type LowCardinality(String),
    is_new LowCardinality(String),
    duration LowCardinality(String),
    address1 String,
    address2 String,
    street String,
    locality String,
    town LowCardinality(String),
    district LowCardinality(String),
    county LowCardinality(String),
    category LowCardinality(String),
    record_status LowCardinality(String)
)
ENGINE = ReplacingMergeTree
ORDER BY transaction_id
TTL sale_date + INTERVAL 7 DAY DELETE
SETTINGS merge_with_ttl_timeout = 300;

--смотрим сколько вставок ждет записи
SELECT database, table, total_bytes, length(entries.query_id) AS requests
FROM system.asynchronous_inserts
WHERE database = 'real_estate' AND table = 'sales_stream';

--проверяем количество активных кусков
SELECT table, count() AS parts, sum(rows) AS rows_on_disk,
       formatReadableSize(sum(bytes_on_disk)) AS size
FROM system.parts
WHERE database = 'real_estate' AND table IN ('sales_stream', 'sales_day_states') AND active
GROUP BY table;

--обновляем журнал
SYSTEM FLUSH LOGS;

--считаем скорость по подтвержденным запросам
SELECT log_comment, countIf(type='QueryFinish') AS confirmed,
       countIf(type!='QueryFinish') AS errors,
       round(confirmed * 1000000 / nullIf(dateDiff('microsecond',min(query_start_time_microseconds),max(event_time_microseconds)),0),1) AS inserts_per_second,
       quantileExact(0.95)(query_duration_ms) AS p95_ms
FROM system.query_log
WHERE startsWith(log_comment,'stream_') AND query_kind='Insert'
  AND type!='QueryStart' AND is_initial_query
GROUP BY log_comment ORDER BY max(event_time) DESC LIMIT 10;

--проверяем размер каждой вставки и число сбросов буфера
SELECT status, count() AS requests, min(rows), max(rows), uniqExact(flush_query_id) AS flushes
FROM system.asynchronous_insert_log
WHERE database='real_estate' AND table='sales_stream'
  AND query_id IN (SELECT query_id FROM system.query_log
      WHERE log_comment='stream_d2ececbf59cf' AND query_kind='Insert' AND type='QueryFinish')
GROUP BY status;
