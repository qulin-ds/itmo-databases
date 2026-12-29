CREATE DATABASE IF NOT EXISTS real_estate;

CREATE TABLE IF NOT EXISTS real_estate.sales_raw_local
(
    `transaction_id` String,
    `price` String,
    `sale_date` String,
    `postcode` String,
    `property_type` String,
    `is_new` String,
    `duration` String,
    `address1` String,
    `address2` String,
    `street` String,
    `locality` String,
    `town` String,
    `district` String,
    `county` String,
    `category` String,
    `record_status` String
)
ENGINE = ReplicatedMergeTree('/estate/{shard}/sales_raw', '{replica}')
ORDER BY tuple()
SETTINGS index_granularity = 8192;

CREATE TABLE IF NOT EXISTS real_estate.sales_typed_local
(
    `transaction_id` UUID,
    `price` UInt32,
    `sale_date` DateTime('UTC'),
    `postcode` String,
    `property_type` Enum8('D' = 1, 'S' = 2, 'T' = 3, 'F' = 4, 'O' = 5),
    `is_new` Enum8('N' = 0, 'Y' = 1),
    `duration` Enum8('F' = 1, 'L' = 2, 'U' = 3),
    `address1` String,
    `address2` String,
    `street` String,
    `locality` LowCardinality(String),
    `town` LowCardinality(String),
    `district` LowCardinality(String),
    `county` LowCardinality(String),
    `category` Enum8('A' = 1, 'B' = 2),
    `record_status` Enum8('A' = 1)
)
ENGINE = ReplicatedMergeTree('/estate/{shard}/sales_typed', '{replica}')
ORDER BY tuple()
SETTINGS index_granularity = 8192;

CREATE TABLE IF NOT EXISTS real_estate.sales_sorted_local
(
    `transaction_id` UUID,
    `price` UInt32,
    `sale_date` DateTime('UTC'),
    `postcode` String,
    `property_type` Enum8('D' = 1, 'S' = 2, 'T' = 3, 'F' = 4, 'O' = 5),
    `is_new` Enum8('N' = 0, 'Y' = 1),
    `duration` Enum8('F' = 1, 'L' = 2, 'U' = 3),
    `address1` String,
    `address2` String,
    `street` String,
    `locality` LowCardinality(String),
    `town` LowCardinality(String),
    `district` LowCardinality(String),
    `county` LowCardinality(String),
    `category` Enum8('A' = 1, 'B' = 2),
    `record_status` Enum8('A' = 1)
)
ENGINE = ReplicatedMergeTree('/estate/{shard}/sales_sorted', '{replica}')
ORDER BY (county, town, property_type, sale_date)
SETTINGS index_granularity = 8192;

CREATE TABLE IF NOT EXISTS real_estate.sales_optimized_local
(
    `transaction_id` UUID CODEC(ZSTD(3)),
    `price` UInt32 CODEC(ZSTD(3)),
    `sale_date` DateTime('UTC') CODEC(Delta(4), ZSTD(3)),
    `postcode` String CODEC(ZSTD(3)),
    `property_type` Enum8('D' = 1, 'S' = 2, 'T' = 3, 'F' = 4, 'O' = 5) CODEC(ZSTD(3)),
    `is_new` Enum8('N' = 0, 'Y' = 1) CODEC(ZSTD(3)),
    `duration` Enum8('F' = 1, 'L' = 2, 'U' = 3) CODEC(ZSTD(3)),
    `address1` String CODEC(ZSTD(3)),
    `address2` String CODEC(ZSTD(3)),
    `street` String CODEC(ZSTD(3)),
    `locality` LowCardinality(String) CODEC(ZSTD(3)),
    `town` LowCardinality(String) CODEC(ZSTD(3)),
    `district` LowCardinality(String) CODEC(ZSTD(3)),
    `county` LowCardinality(String) CODEC(ZSTD(3)),
    `category` Enum8('A' = 1, 'B' = 2) CODEC(ZSTD(3)),
    `record_status` Enum8('A' = 1) CODEC(ZSTD(3)),
    PROJECTION by_county_type
    (
        SELECT
            county,
            property_type,
            count(),
            sum(price)
        GROUP BY
            county,
            property_type
    )
)
ENGINE = ReplicatedMergeTree('/estate/{shard}/sales_optimized', '{replica}')
ORDER BY (county, town, property_type, sale_date)
SETTINGS index_granularity = 8192;

CREATE TABLE IF NOT EXISTS real_estate.sales_day_states_local
(
    `day` Date,
    `town` LowCardinality(String),
    `ids` AggregateFunction(uniqExact, UUID),
    `low` SimpleAggregateFunction(min, UInt32),
    `high` SimpleAggregateFunction(max, UInt32)
)
ENGINE = ReplicatedAggregatingMergeTree('/estate/{shard}/sales_day_states', '{replica}')
ORDER BY (day, town)
SETTINGS index_granularity = 8192;

CREATE TABLE IF NOT EXISTS real_estate.sales_stream_local
(
    `transaction_id` UUID,
    `price` UInt32,
    `sale_date` DateTime('UTC'),
    `postcode` String,
    `property_type` LowCardinality(String),
    `is_new` LowCardinality(String),
    `duration` LowCardinality(String),
    `address1` String,
    `address2` String,
    `street` String,
    `locality` String,
    `town` LowCardinality(String),
    `district` LowCardinality(String),
    `county` LowCardinality(String),
    `category` LowCardinality(String),
    `record_status` LowCardinality(String)
)
ENGINE = ReplicatedReplacingMergeTree('/estate/{shard}/sales_stream', '{replica}')
ORDER BY transaction_id
TTL sale_date + toIntervalDay(7)
SETTINGS merge_with_ttl_timeout = 300, index_granularity = 8192;

CREATE TABLE IF NOT EXISTS real_estate.property_types
(
    `code` String,
    `description` String
)
ENGINE = MergeTree
ORDER BY code
SETTINGS index_granularity = 8192;

CREATE MATERIALIZED VIEW IF NOT EXISTS real_estate.sales_day_mv
TO real_estate.sales_day_states_local AS
SELECT toDate(sale_date) AS day, town, uniqExactState(transaction_id) AS ids,
       min(price) AS low, max(price) AS high
FROM real_estate.sales_stream_local GROUP BY day,town;

CREATE TABLE IF NOT EXISTS real_estate.block_test (batch UUID, id UInt64) ENGINE=ReplicatedMergeTree('/estate/{shard}/block_test','{replica}') ORDER BY (batch,id);

CREATE TABLE IF NOT EXISTS real_estate.probe_local (id UInt64) ENGINE=ReplicatedMergeTree('/estate/{shard}/probe','{replica}') ORDER BY id;
