CREATE DATABASE IF NOT EXISTS real_estate;

CREATE TABLE IF NOT EXISTS real_estate.sales_raw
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
ENGINE = Distributed(estate, real_estate, sales_raw_local, cityHash64(toUUID(replaceAll(replaceAll(transaction_id, '{', ''), '}', ''))));

CREATE TABLE IF NOT EXISTS real_estate.sales_typed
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
ENGINE = Distributed(estate, real_estate, sales_typed_local, cityHash64(transaction_id));

CREATE TABLE IF NOT EXISTS real_estate.sales_sorted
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
ENGINE = Distributed(estate, real_estate, sales_sorted_local, cityHash64(transaction_id));

CREATE TABLE IF NOT EXISTS real_estate.sales_optimized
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
ENGINE = Distributed(estate, real_estate, sales_optimized_local, cityHash64(transaction_id));

CREATE TABLE IF NOT EXISTS real_estate.sales_day_states
(
    `day` Date,
    `town` LowCardinality(String),
    `ids` AggregateFunction(uniqExact, UUID),
    `low` SimpleAggregateFunction(min, UInt32),
    `high` SimpleAggregateFunction(max, UInt32)
)
ENGINE = Distributed(estate, real_estate, sales_day_states_local, cityHash64(town));

CREATE TABLE IF NOT EXISTS real_estate.sales_stream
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
ENGINE = Distributed(estate, real_estate, sales_stream_local, cityHash64(transaction_id));

CREATE TABLE IF NOT EXISTS real_estate.property_types
(
    `code` String,
    `description` String
)
ENGINE = MergeTree
ORDER BY code
SETTINGS index_granularity = 8192;

CREATE VIEW IF NOT EXISTS real_estate.sales_day_live AS SELECT day,town,uniqExactMerge(ids) AS deals,min(low) AS min_price,max(high) AS max_price FROM real_estate.sales_day_states GROUP BY day,town;

CREATE MATERIALIZED VIEW IF NOT EXISTS real_estate.sales_day_fast
REFRESH EVERY 1 MINUTE ENGINE=MergeTree ORDER BY (day,town) AS SELECT * FROM real_estate.sales_day_live;

CREATE TABLE IF NOT EXISTS real_estate.probe (id UInt64) ENGINE=Distributed(estate,real_estate,probe_local,id);
