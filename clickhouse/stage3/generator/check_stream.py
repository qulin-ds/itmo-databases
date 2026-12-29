import base64
import os
import urllib.request
import urllib.parse
import uuid
import datetime as dt
import json
import argparse
from stream import sale

def sql(query, **params):
    url='http://127.0.0.1:8123/?'+urllib.parse.urlencode(params)
    auth=os.getenv('CH_USER','student')+':'+os.getenv('CH_PASSWORD','student')
    headers={'Authorization':'Basic '+base64.b64encode(auth.encode()).decode()}
    req=urllib.request.Request(url,query.encode(),headers)
    with urllib.request.urlopen(req,timeout=60) as res:
        return res.read().decode().strip()

def demo():
    # проверяем повтор в разных блоках
    row=sale(False)
    row['town']='DEMO'
    def add():
        sql('INSERT INTO real_estate.sales_stream FORMAT JSONEachRow\n'+json.dumps(row),
            async_insert=1,wait_for_async_insert=1,async_insert_deduplicate=0)
    def total():
        return int(sql('SELECT sum(deals) FROM real_estate.sales_day_live'))
    def copies(final=False):
        return int(sql('SELECT count() FROM real_estate.sales_stream '+('FINAL' if final else '')+
                       " WHERE transaction_id=toUUID('"+row['transaction_id']+"')"))
    before=total()
    add()
    add()
    print('fresh copies, FINAL, new deals:',copies(),copies(True),total()-before)
    assert copies(True)==1 and total()==before+1
    # проверяем позднюю запись и повтор после удаления деталей
    row['transaction_id']=str(uuid.uuid4())
    row['sale_date']=(dt.datetime.now(dt.timezone.utc)-dt.timedelta(days=40)).strftime('%Y-%m-%d %H:%M:%S')
    add()
    assert total()==before+2
    for i in range(2):
        if i:
            add()
        sql('OPTIMIZE TABLE real_estate.sales_stream FINAL')
        print('old copies after merge, new deals:',copies(),total()-before)
        assert copies()==0 and total()==before+2
    sql('SYSTEM REFRESH VIEW real_estate.sales_day_fast')
    sql('SYSTEM WAIT VIEW real_estate.sales_day_fast')
    assert sql('SELECT * FROM real_estate.sales_day_fast ORDER BY day,town')==sql('SELECT * FROM real_estate.sales_day_live ORDER BY day,town')
    print('snapshot OK',total())

if __name__=='__main__':
    p=argparse.ArgumentParser()
    g=p.add_mutually_exclusive_group(required=True)
    g.add_argument('--days',type=int,choices=range(1,32),metavar='1..31')
    g.add_argument('--demo',action='store_true')
    args=p.parse_args()
    if args.days:
        sql('ALTER TABLE real_estate.sales_stream MODIFY TTL sale_date + toIntervalDay({days:UInt32}) DELETE',param_days=args.days)
        print(sql('SHOW CREATE TABLE real_estate.sales_stream'))
    else:
        demo()
