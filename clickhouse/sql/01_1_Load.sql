/*
--создаем исходную таблицу
CREATE TABLE real_estate.sales_raw
(
    transaction_id String,
    price String,
    sale_date String,
    postcode String,
    property_type String,
    is_new String,
    duration String,
    address1 String,
    address2 String,
    street String,
    locality String,
    town String,
    district String,
    county String,
    category String,
    record_status String
)
ENGINE = MergeTree() --выбираем механизм хранения данных для целой таблицы
ORDER BY tuple();

--загружаем данные
INSERT INTO real_estate.sales_raw
SELECT *
FROM url(
    'https://price-paid-data.publicdata.landregistry.gov.uk/pp-complete.csv',
    'CSV',
    'transaction_id String,
     price String,
     sale_date String,
     postcode String,
     property_type String,
     is_new String,
     duration String,
     address1 String,
     address2 String,
     street String,
     locality String,
     town String,
     district String,
     county String,
     category String,
     record_status String'
);

--создаем справочник типов жилья
CREATE TABLE real_estate.property_types
(
    code String,
    description String
)
ENGINE = MergeTree()
ORDER BY code;

--заполняем справочник
INSERT INTO real_estate.property_types VALUES
('D', 'Отдельно стоящий дом'),
('S', 'Дом на две семьи с общей стеной'),
('T', 'Дом в ряду'),
('F', 'Квартира'),
('O', 'Другое');
*/

--смотрим структуру таблицы
DESCRIBE TABLE real_estate.sales_raw;

--проверяем количество строк
SELECT count()
FROM real_estate.sales_raw;

--считаем сделки по годам
SELECT
    substring(sale_date, 1, 4) AS year,
    count() AS transactions
FROM real_estate.sales_raw
GROUP BY year
ORDER BY year;

--проверяем справочник
SELECT * FROM real_estate.property_types ORDER BY code;
