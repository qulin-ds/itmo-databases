--проверяем два шарда и реплики
SELECT shard_num, replica_num, host_name, port, errors_count
FROM system.clusters WHERE cluster='estate'
ORDER BY shard_num, replica_num;

--смотрим локальные данные на каждом узле
SELECT hostName() AS node, table, sum(rows) AS rows_on_disk
FROM clusterAllReplicas('estate',system.parts)
WHERE active AND database='real_estate'
GROUP BY node,table ORDER BY table,node;

--считаем сделки по одной реплике каждого шарда
SELECT _shard_num AS shard, count() AS deals
FROM real_estate.sales_stream FINAL GROUP BY shard ORDER BY shard;

--проверяем общий итог по городам
SELECT * FROM real_estate.sales_day_live ORDER BY day DESC,town LIMIT 20;
