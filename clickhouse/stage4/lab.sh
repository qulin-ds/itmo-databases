#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CH_PASSWORD="${CH_PASSWORD:-student}"
nodes='s1r1 s1r2 s2r1 s2r2'
project=estate4
if [[ ${LAB_SAMPLE:-0} == 1 ]]; then project=estate4sample; fi
dc(){ docker compose -p "$project" -f compose.yaml "$@"; }
client(){
  local server=$1; shift
  dc exec -T "$server" clickhouse-client --user student --password "$CH_PASSWORD" --max_threads 2 "$@"
}
query(){ client "$1" --query "$2"; }
source_query(){ docker exec -i clickhouse-lab clickhouse-client --user student --password "${SOURCE_PASSWORD:-student}" --max_threads 2 --query "$1"; }
ready(){
  for i in {1..90}; do
    if query "$1" "SELECT count() FROM system.zookeeper WHERE path='/'" >/dev/null 2>&1; then return; fi
    sleep 1
  done
  dc logs --tail 12 "$1" keeper
  return 1
}
sync_table(){
  for n in $nodes; do query "$n" "SYSTEM SYNC REPLICA real_estate.$1 LIGHTWEIGHT"; done
}
init(){
  dc up -d keeper gateway $nodes
  for n in $nodes gateway; do ready "$n"; done
  for n in $nodes; do client "$n" --multiquery < sql/local.sql; done
  client gateway --multiquery < sql/gateway.sql
  for n in $nodes gateway; do
    if [[ $(query "$n" 'SELECT count() FROM real_estate.property_types') == 0 ]]; then
      source_query 'SELECT * FROM real_estate.property_types FORMAT Native' | client "$n" --query 'INSERT INTO real_estate.property_types FORMAT Native'
    fi
    [[ $(query "$n" 'SELECT uniqExact(code)=5 AND count()=5 FROM real_estate.property_types') == 1 ]]
  done
  query gateway "SELECT hostName() FROM clusterAllReplicas('estate',system.one)"
}
copy_table(){
  local t=$1 filter=$2 name="real_estate.$1"
  local old
  old=$(query gateway "SELECT count() FROM $name")
  if [[ "$old" != 0 ]]; then echo "$name already contains rows, skipping copy"; return; fi
  source_query "SELECT * FROM $name $filter FORMAT Native" |
     client gateway --query "INSERT INTO $name SETTINGS async_insert=0, distributed_foreground_insert=1 FORMAT Native"
  sync_table "${t}_local"
}
migrate(){
  local filter t dst src fields='count(),sum(cityHash64(*))'
  for t in sales_raw sales_typed sales_sorted sales_optimized; do
    filter=''
    if [[ "$project" == estate4sample ]]; then
      filter='WHERE cityHash64(transaction_id) % 320 = 0'
      if [[ "$t" == sales_raw ]]; then
        filter="WHERE cityHash64(toUUID(replaceAll(replaceAll(transaction_id,'{',''),'}',''))) % 320 = 0"
      fi
    fi
    copy_table "$t" "$filter"
    dst=$(query gateway "SELECT $fields FROM real_estate.$t")
    src=$(source_query "SELECT $fields FROM real_estate.$t $filter")
    echo "$t $dst"
    [[ "$src" == "$dst" ]] || { echo "Mismatch or partial copy: $t"; return 1; }
  done
  copy_table sales_day_states ''
  copy_table sales_stream ''
  sync_table sales_day_states_local
  query gateway 'SYSTEM REFRESH VIEW real_estate.sales_day_fast'
  query gateway 'SYSTEM WAIT VIEW real_estate.sales_day_fast'
  local totals='SELECT day,town,deals,min_price,max_price FROM real_estate.sales_day_live ORDER BY day,town'
  src=$(source_query "$totals")
  dst=$(query gateway "$totals")
  [[ "$src" == "$dst" && -n "$dst" ]] || { echo 'daily aggregates mismatch'; return 1; }
  echo 'daily aggregates match'
}
block(){
  local batch=$(uuidgen)
  local q="INSERT INTO real_estate.block_test SETTINGS async_insert=0, insert_deduplicate=1 VALUES ('$batch',1),('$batch',2),('$batch',3)"
  query s1r1 "$q"
  query s1r1 "$q"
  sync_table block_test
  for n in s1r1 s1r2; do
    local rows=$(query "$n" "SELECT count() FROM real_estate.block_test WHERE batch=toUUID('$batch')")
    echo "$n $batch $rows"
    [[ "$rows" == 3 ]] || return 1
  done
}
load(){ dc run --rm --no-deps load --seconds "${1:-15}" --rate "${2:-1150}"; }
restore(){ dc start s1r1 s1r2; }
fail(){
  dc run --rm --no-deps load --seconds 1 --rate 10 --workers 2
  trap restore EXIT
  load 25 1050 & pid=$!
  sleep 4
  dc stop -t 6 s1r1
  query gateway 'SYSTEM FLUSH DISTRIBUTED real_estate.sales_stream'
  query gateway 'SELECT _shard_num,count() FROM real_estate.sales_stream GROUP BY _shard_num SETTINGS skip_unavailable_shards=0'
  wait "$pid"
  query gateway 'SYSTEM FLUSH DISTRIBUTED real_estate.sales_stream'
  dc start s1r1
  ready s1r1
  sync_table sales_stream_local
  sync_table sales_day_states_local
  query gateway "SELECT hostName(),active_replicas,queue_size FROM clusterAllReplicas('estate',system.replicas) WHERE table='sales_stream_local'"
  trap - EXIT
}
outage(){
  local id=$(( $(date +%s) * 2 ))
  trap restore EXIT
  dc stop -t 6 s1r1 s1r2
  query gateway "INSERT INTO real_estate.probe SETTINGS async_insert=0, distributed_foreground_insert=0 VALUES ($id)"
  sleep 2
  query gateway "SELECT table,data_files,last_exception FROM system.distribution_queue WHERE table='probe'"
  if query gateway 'SELECT count() FROM real_estate.probe SETTINGS skip_unavailable_shards=0'; then echo 'Unexpected read success'; return 1; fi
  restore
  ready s1r1; ready s1r2
  query gateway 'SYSTEM FLUSH DISTRIBUTED real_estate.probe'
  sync_table probe_local
  [[ $(query s1r1 "SELECT count() FROM real_estate.probe_local WHERE id=$id") == 1 ]]
  echo "row $id delivered"
  trap - EXIT
}
case ${1:-help} in
 up) init ;;
 migrate) migrate ;;
 load) load "${2:-15}" "${3:-1150}" ;;
 dedup) block ;;
 replica) fail ;;
 outage) outage ;;
 checks) for file in checks/*.sql; do client gateway --multiquery < "$file"; done ;;
 stop) dc stop ;;
 *) echo 'bash lab.sh up | migrate | load | dedup | replica | outage | checks | stop' ;;
esac
