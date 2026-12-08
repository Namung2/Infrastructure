#!/usr/bin/env python3
"""k6 raw(json.gz) 에서 초 단위 실패를 집계해 중단 구간(첫 실패~마지막 실패)과 엔드포인트별 실패 수를 출력한다.
사용: tests/chaos/outage.py <k6-raw.json.gz> [kill-time HH:MM:SS]"""
import sys, json, gzip, collections, datetime
path = sys.argv[1]; kill = sys.argv[2] if len(sys.argv) > 2 else None
fails = collections.defaultdict(int); total = collections.defaultdict(int); byname = collections.Counter()
first = last = None
with gzip.open(path, 'rt') as f:
    for line in f:
        try: o = json.loads(line)
        except: continue
        if o.get('type') != 'Point' or o.get('metric') != 'http_reqs': continue
        ts = o['data']['time'][:19]; t = datetime.datetime.fromisoformat(ts.replace('Z','+00:00')).astimezone()
        sec = t.strftime('%H:%M:%S'); total[sec] += 1
        st = o['data']['tags'].get('status', '0')
        if st != '200':
            fails[sec] += 1; byname[(o['data']['tags'].get('name'), st)] += 1
            first = first or sec; last = sec
n_total = sum(total.values()); n_fail = sum(fails.values())
print(f"requests={n_total} failures={n_fail} ({100*n_fail/max(n_total,1):.2f}%)")
if first:
    t0 = datetime.datetime.strptime(first, '%H:%M:%S'); t1 = datetime.datetime.strptime(last, '%H:%M:%S')
    print(f"first failure {first}, last failure {last}, outage window {(t1-t0).seconds}s" + (f", kill at {kill} → first failure after {(t0-datetime.datetime.strptime(kill,'%H:%M:%S')).seconds}s" if kill else ""))
    secs_with_fail = sum(1 for s in fails if fails[s] > 0)
    print(f"seconds with any failure: {secs_with_fail}")
else:
    print("no failures")
for (n, st), v in sorted(byname.items()): print(f"  {n:14s} status={st:4s} {v}")
