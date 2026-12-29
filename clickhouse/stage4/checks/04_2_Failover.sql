--смотрим очередь доставки на входном сервере
SELECT table, data_path, data_files, error_count, last_exception
FROM system.distribution_queue WHERE database='real_estate';

--проверяем статус доступных реплик
SELECT hostName() AS node, table, is_readonly, active_replicas, total_replicas,
       queue_size, absolute_delay, log_pointer, log_max_index
FROM clusterAllReplicas('estate',system.replicas)
WHERE database='real_estate' AND table IN ('sales_stream_local','probe_local')
ORDER BY node,table SETTINGS skip_unavailable_shards=1;

--смотрим что осталось получить после запуска
SELECT hostName() AS node, table, type, source_replica, num_tries, last_exception
FROM clusterAllReplicas('estate',system.replication_queue)
WHERE database='real_estate' LIMIT 20 SETTINGS skip_unavailable_shards=1;
