--смотрим распределение сделок по шардам
SELECT _shard_num AS shard, count() AS deals
FROM real_estate.sales_raw GROUP BY shard ORDER BY shard;

--проверяем что один UUID не попал на разные шарды
SELECT transaction_id, uniqExact(_shard_num) AS shards
FROM real_estate.sales_stream GROUP BY transaction_id HAVING shards > 1 LIMIT 10;

--сравниваем хеш UUID и ключ по признаку с одним значением
SELECT cityHash64(toUUID(replaceAll(replaceAll(transaction_id,'{',''),'}',''))) % 2 + 1 AS good,
       cityHash64(record_status) % 2 + 1 AS bad, count() AS deals
FROM real_estate.sales_raw GROUP BY good,bad ORDER BY good,bad;

--оцениваем долю перемещений при добавлении третьего равного шарда
WITH cityHash64(transaction_id) AS h
SELECT count() AS deals, countIf(h % 2 != h % 3) AS moved,
       round(100 * moved / nullIf(deals,0),2) AS moved_percent
FROM real_estate.sales_typed;
