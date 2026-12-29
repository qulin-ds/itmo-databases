--меняем срок командой python3 check_stream.py --days 7
--проверяем срок хранения по времени сделки
SHOW CREATE TABLE real_estate.sales_stream;

--считаем строки которые ждут удаления
WITH (SELECT toUInt32(extract(create_table_query, 'toIntervalDay[^0-9]*([0-9]+)'))
      FROM system.tables WHERE database='real_estate' AND name='sales_stream') AS days_to_keep
SELECT countIf(sale_date + toIntervalDay(days_to_keep) <= now()) AS expired,
       min(sale_date) AS oldest, max(sale_date) AS newest
FROM real_estate.sales_stream;

--смотрим сколько старых сделок осталось в сводке по полным дням
WITH (SELECT toUInt32(extract(create_table_query, 'toIntervalDay[^0-9]*([0-9]+)'))
      FROM system.tables WHERE database='real_estate' AND name='sales_stream') AS days_to_keep
SELECT day, sum(deals) AS deals
FROM real_estate.sales_day_live
WHERE day < toDate(now('UTC')) - days_to_keep
GROUP BY day ORDER BY day DESC;

--смотрим сроки удаления по кускам
SELECT name, rows, delete_ttl_info_min, delete_ttl_info_max
FROM system.parts WHERE database='real_estate' AND table='sales_stream' AND active
ORDER BY name LIMIT 20;

--меняем срок хранения в днях только для потоковой таблицы
-- ALTER TABLE real_estate.sales_stream MODIFY TTL sale_date + toIntervalDay({days:UInt32}) DELETE;

--принудительно запускаем слияние для проверки на маленькой таблице
-- OPTIMIZE TABLE real_estate.sales_stream FINAL;
