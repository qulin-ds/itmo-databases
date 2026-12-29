import argparse
import asyncio
import base64
import collections
import datetime as dt
import json
import os
import random
import time
import urllib.parse
import uuid

clock = time.monotonic
cities = [('LONDON','GREATER LONDON'), ('LEEDS','WEST YORKSHIRE'),
          ('MANCHESTER','GREATER MANCHESTER'), ('LIVERPOOL','MERSEYSIDE')]

def sale(late):
    town, county = random.choice(cities)
    date = dt.datetime.now(dt.timezone.utc)
    if late:
        date -= dt.timedelta(days=random.randint(1, 30))
    return dict(transaction_id=str(uuid.uuid4()), price=random.randint(50000, 1000000),
                sale_date=date.strftime('%Y-%m-%d %H:%M:%S'), postcode='AB1 2CD',
                property_type=random.choice('DSTFO'), is_new=random.choice('YN'),
                duration=random.choice('FL'), address1=str(random.randint(1,200)),
                address2='', street='HIGH STREET', locality='', town=town,
                district=town, county=county, category='A', record_status='A')

# отправляем одну строку и ждем ответ после сброса буфера
async def send(reader, writer, header, body):
    writer.write(header + str(len(body)).encode() + b'\r\n\r\n' + body)
    await writer.drain()
    head = await reader.readuntil(b'\r\n\r\n')
    fields = {k.lower(): v.strip() for k,v in
              (line.split(b':',1) for line in head.split(b'\r\n')[1:] if line)}
    data = bytearray()
    if fields.get(b'transfer-encoding') == b'chunked':
        while True:
            n = int((await reader.readline()).split(b';')[0],16)
            if not n:
                while (await reader.readline()).strip():
                    pass
                break
            data.extend(await reader.readexactly(n))
            await reader.readexactly(2)
    elif b'content-length' in fields:
        data.extend(await reader.readexactly(int(fields[b'content-length'])))
    else:
        raise RuntimeError(head[:200])
    if head.split()[1] != b'200' or data.strip():
        raise RuntimeError(data[:350])
    return fields.get(b'connection',b'').lower() == b'close'

async def run(args):
    tag = 'stream_' + uuid.uuid4().hex[:12]
    params = dict(query='INSERT INTO real_estate.sales_stream FORMAT JSONEachRow',
                  async_insert=1, wait_for_async_insert=1, async_insert_deduplicate=0,
                  async_insert_use_adaptive_busy_timeout=0, async_insert_busy_timeout_ms=80,
                  log_comment=tag)
    user = os.getenv('CH_USER','student')
    password = os.getenv('CH_PASSWORD','student')
    token = base64.b64encode((user+':'+password).encode()).decode()
    header = ('POST /?'+urllib.parse.urlencode(params)+' HTTP/1.1\r\nHost: localhost\r\n'
              'Authorization: Basic '+token+'\r\nContent-Length: ').encode()
    recent = collections.deque(maxlen=1000)
    latency = collections.deque(maxlen=100000)
    counts = collections.Counter()
    stop = asyncio.Event()
    start = clock()
    async def worker(index):
        writer = None
        try:
            while not stop.is_set() and (not args.seconds or index < args.seconds*args.rate):
                await asyncio.sleep(max(0, start + index/args.rate - clock()))
                if stop.is_set():
                    break
                if writer is None:
                    reader,writer = await asyncio.open_connection('127.0.0.1',8123)
                x = random.random()
                kind = 'duplicate' if recent and x<0.05 else 'late' if x<0.10 else 'new'
                body = random.choice(recent) if kind=='duplicate' else json.dumps(sale(kind=='late')).encode()
                t = clock()
                close = await asyncio.wait_for(send(reader,writer,header,body),10)
                latency.append((clock()-t)*1000)
                counts[kind]+=1
                counts['ok']+=1
                if kind!='duplicate':
                    recent.append(body)
                if close:
                    writer.close()
                    writer = None
                index += args.workers
        except Exception as error:
            if not stop.is_set():
                print(repr(error),flush=True)
            counts['errors']+=1
            stop.set()
        finally:
            if writer:
                writer.close()
    print(tag,flush=True)
    tasks=[asyncio.create_task(worker(i)) for i in range(args.workers)]
    last,prev=start,0
    pending=set(tasks)
    while pending:
        _,pending=await asyncio.wait(pending,timeout=5)
        now=clock()
        print('seconds %.2f  confirmed/s %.1f  errors %d' %
              (now-start,(counts['ok']-prev)/(now-last),counts['errors']),flush=True)
        last,prev=now,counts['ok']
    print(dict(counts),'overall/s',round(counts['ok']/(clock()-start),1),
          'p95_ms',round(sorted(latency)[int(.95*len(latency))],1) if latency else None)
    if counts['errors']:
        raise SystemExit(1)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--seconds', type=int, default=15, help='0 для непрерывной записи')
    p.add_argument('--rate',type=int,default=1150)
    p.add_argument('--workers',type=int,default=160)
    args=p.parse_args()
    if args.rate<1 or args.seconds<0 or args.workers<1:
        p.error('проверь параметры')
    asyncio.run(run(args))
