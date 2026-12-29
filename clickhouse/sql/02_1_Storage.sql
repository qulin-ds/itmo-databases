--сравниваем размеры таблиц
SELECT
    table,
    sum(rows) AS total_rows,
    formatReadableSize(sum(bytes_on_disk)) AS disk_size,
    formatReadableSize(
        sum(data_uncompressed_bytes)
    ) AS original_size,
    round(
        sum(data_uncompressed_bytes) /
        sum(data_compressed_bytes), 2
    ) AS compression_ratio
FROM system.parts
WHERE database = 'real_estate'
    AND table IN (
        'sales_raw',
        'sales_typed',
        'sales_sorted',
        'sales_optimized'
    )
    AND active
GROUP BY table
ORDER BY sum(bytes_on_disk) DESC;

--смотрим какой столбец сжимается хуже всего
SELECT
    name,
    type,
    formatReadableSize(data_compressed_bytes) AS compressed,
    formatReadableSize(data_uncompressed_bytes) AS uncompressed,
    round(
        data_uncompressed_bytes /
        nullIf(data_compressed_bytes, 0), 2
    ) AS compression_ratio
FROM system.columns
WHERE database = 'real_estate'
    AND table = 'sales_optimized'
ORDER BY compression_ratio;

--проверяем цены даты и значения категорий
SELECT
    min(toUInt64(price)) AS min_price,
    max(toUInt64(price)) AS max_price,
    min(sale_date) AS min_date,
    max(sale_date) AS max_date,
    groupUniqArray(property_type) AS types,
    groupUniqArray(is_new) AS new_values,
    groupUniqArray(duration) AS durations,
    groupUniqArray(category) AS categories,
    groupUniqArray(record_status) AS statuses
FROM real_estate.sales_raw;

--проверяем UUID и даты перед сменой типов
SELECT
    countIf(
        toUUIDOrNull(
            replaceAll(
                replaceAll(transaction_id, '{', ''),
                '}', ''
            )
        ) IS NULL
    ) AS invalid_uuid,
    countIf(
        toDateTimeOrNull(concat(sale_date, ':00'), 'UTC')
        IS NULL
    ) AS invalid_dates,
    uniqExact(town) AS unique_towns,
    uniqExact(county) AS unique_counties,
    uniqExact(district) AS unique_districts,
    uniqExact(locality) AS unique_localities
FROM real_estate.sales_raw;

/*
--создаем таблицу с новыми типами
CREATE TABLE real_estate.sales_typed
(
    transaction_id UUID,
    price UInt32,
    sale_date DateTime('UTC'),
    postcode String,

    property_type Enum8(
        'D' = 1,
        'S' = 2,
        'T' = 3,
        'F' = 4,
        'O' = 5
    ),

    is_new Enum8('Y' = 1, 'N' = 0),

    duration Enum8(
        'F' = 1,
        'L' = 2,
        'U' = 3
    ),

    address1 String,
    address2 String,
    street String,
    locality LowCardinality(String),
    town LowCardinality(String),
    district LowCardinality(String),
    county LowCardinality(String),

    category Enum8('A' = 1, 'B' = 2),
    record_status Enum8('A' = 1)
)
ENGINE = MergeTree()
ORDER BY tuple();

--преобразуем данные и переносим их в таблицу
INSERT INTO real_estate.sales_typed
SELECT
    toUUID(
        replaceAll(
            replaceAll(transaction_id, '{', ''),
            '}', ''
        )
    ),
    toUInt32(price),
    toDateTime(concat(sale_date, ':00'), 'UTC'),
    postcode,
    property_type,
    is_new,
    duration,
    address1,
    address2,
    street,
    locality,
    town,
    district,
    county,
    category,
    record_status
FROM real_estate.sales_raw;

--задаем ключ сортировки
CREATE TABLE real_estate.sales_sorted
AS real_estate.sales_typed
ENGINE = MergeTree()
ORDER BY (county, town, property_type, sale_date);

--переносим данные в отсортированную таблицу
INSERT INTO real_estate.sales_sorted
SELECT *
FROM real_estate.sales_typed;

--добавляем кодеки сжатия
CREATE TABLE real_estate.sales_optimized
(
    transaction_id UUID CODEC(ZSTD(3)),
    price UInt32 CODEC(ZSTD(3)),
    sale_date DateTime('UTC') CODEC(Delta, ZSTD(3)),
    postcode String CODEC(ZSTD(3)),

    property_type Enum8(
        'D' = 1,
        'S' = 2,
        'T' = 3,
        'F' = 4,
        'O' = 5
    ) CODEC(ZSTD(3)),

    is_new Enum8('Y' = 1, 'N' = 0)
        CODEC(ZSTD(3)),

    duration Enum8('F' = 1, 'L' = 2, 'U' = 3)
        CODEC(ZSTD(3)),

    address1 String CODEC(ZSTD(3)),
    address2 String CODEC(ZSTD(3)),
    street String CODEC(ZSTD(3)),

    locality LowCardinality(String) CODEC(ZSTD(3)),
    town LowCardinality(String) CODEC(ZSTD(3)),
    district LowCardinality(String) CODEC(ZSTD(3)),
    county LowCardinality(String) CODEC(ZSTD(3)),

    category Enum8('A' = 1, 'B' = 2)
        CODEC(ZSTD(3)),

    record_status Enum8('A' = 1)
        CODEC(ZSTD(3))
)
ENGINE = MergeTree()
ORDER BY (county, town, property_type, sale_date);

--переносим данные в оптимизированную таблицу
INSERT INTO real_estate.sales_optimized
SELECT *
FROM real_estate.sales_sorted;
*/
