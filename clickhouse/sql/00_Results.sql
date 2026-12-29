--записываем логи
SYSTEM FLUSH LOGS;

--сравниваем время выполнения и объем чтения
SELECT log_comment, count() AS runs, medianExact(query_duration_ms) AS ms,
    medianExact(read_rows) AS rows_read, formatReadableSize(medianExact(read_bytes)) AS bytes_read,
    formatReadableSize(max(memory_usage)) AS peak_memory
FROM system.query_log
WHERE type='QueryFinish' AND startsWith(log_comment,'lab15_') AND is_initial_query
GROUP BY log_comment ORDER BY ms DESC;
