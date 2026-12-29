--проверяем повторы командой python3 check_stream.py --demo после остановки генератора
--сравниваем физические строки с уникальными сделками
SELECT count() AS stored, uniqExact(transaction_id) AS unique_deals,
       stored - unique_deals AS duplicates
FROM real_estate.sales_stream;

--считаем сделки до завершения фоновых слияний
SELECT count() AS deals FROM real_estate.sales_stream FINAL;

--проверяем совпадение сделки по UUID
SELECT transaction_id, count() AS copies
FROM real_estate.sales_stream
GROUP BY transaction_id HAVING copies > 1
ORDER BY copies DESC LIMIT 10;

--смотрим последние слияния
SELECT event_time, rows, length(merged_from) AS source_parts, duration_ms
FROM system.part_log
WHERE database='real_estate' AND table='sales_stream' AND event_type='MergeParts'
ORDER BY event_time DESC LIMIT 10;
