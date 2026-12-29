--находим самый большой кусок таблицы и путь к нему
SELECT
    name,
    rows,
    part_type,
    formatReadableSize(bytes_on_disk) AS size,
    path
FROM system.parts
WHERE database = 'real_estate'
    AND table = 'sales_raw'
    AND active AND part_type = 'Wide'
ORDER BY rows DESC
LIMIT 1;

--смотрим как идет загрузка
SELECT
    query_id,
    elapsed,
    read_rows,
    written_rows,
    formatReadableSize(read_bytes) AS read_size,
    formatReadableSize(memory_usage) AS memory
FROM system.processes
WHERE query LIKE 'INSERT%';

--смотрим структуру system.parts
DESCRIBE TABLE system.parts;
