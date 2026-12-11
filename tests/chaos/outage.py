#!/usr/bin/env python3
"""k6 원본 결과에서 실패 구간과 엔드포인트별 실패 수를 계산한다.
사용: outage.py <k6-raw.json.gz> [차단 시각 HH:MM:SS]"""
import collections
import datetime
import gzip
import json
import sys


def read_failures(path):
    """(전체 요청 수, 실패 시각 목록, (엔드포인트, 상태코드)별 실패 수)"""
    total = 0
    failed_at = []
    by_endpoint = collections.Counter()
    with gzip.open(path, "rt") as lines:
        for line in lines:
            try:
                point = json.loads(line)
            except ValueError:
                continue
            if point.get("type") != "Point" or point.get("metric") != "http_reqs":
                continue
            total += 1
            tags = point["data"]["tags"]
            if tags.get("status") != "200":
                failed_at.append(datetime.datetime.strptime(point["data"]["time"][:19], "%Y-%m-%dT%H:%M:%S"))
                by_endpoint[(tags.get("name"), tags.get("status", "0"))] += 1
    return total, sorted(failed_at), by_endpoint


def main():
    path = sys.argv[1]
    total, failed_at, by_endpoint = read_failures(path)
    print(f"requests={total} failures={len(failed_at)} ({100 * len(failed_at) / max(total, 1):.2f}%)")
    if len(sys.argv) > 2 and failed_at:
        kill = datetime.datetime.combine(failed_at[0].date(), datetime.datetime.strptime(sys.argv[2], "%H:%M:%S").time())
        failed_at = [t for t in failed_at if t >= kill]
    if not failed_at:
        print("no failures")
        return
    first, last = failed_at[0], failed_at[-1]
    print(f"first failure {first:%H:%M:%S}, last {last:%H:%M:%S}, window {int((last - first).total_seconds())}s, "
          f"seconds with failures {len(set(failed_at))}")
    if len(sys.argv) > 2:
        print(f"kill -> first failure {int((first - kill).total_seconds())}s, kill -> recovery {int((last - kill).total_seconds())}s")
    for (endpoint, status), count in sorted(by_endpoint.items()):
        print(f"  {endpoint:14s} status={status:4s} {count}")


if __name__ == "__main__":
    main()
