--проверяем результат двух вставок одного блока на первом шарде
SELECT hostName() AS node, batch, count() AS stored, uniqExact(id) AS unique_ids
FROM clusterAllReplicas('estate',real_estate.block_test)
GROUP BY node,batch ORDER BY batch,node;

--смотрим окно дедупликации
SELECT name,value FROM system.merge_tree_settings
WHERE name IN ('replicated_deduplication_window','replicated_deduplication_window_seconds');
