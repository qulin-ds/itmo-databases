--проверяем количество сделок и последнюю дату
SELECT count(), max(sale_date) FROM real_estate.sales_raw;

--ищем повторы по UUID из генератора
SELECT transaction_id, sale_date, count() AS copies
FROM real_estate.sales_raw WHERE transaction_id = '{UUID}'
GROUP BY transaction_id, sale_date;
