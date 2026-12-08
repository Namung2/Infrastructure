#!/usr/bin/env python3
"""리포트용 차트를 k6 원본 결과(evidence/load/*/-raw.json.gz, -summary.json)에서 생성한다. 수치는 모두 실측 파일에서 읽는다.
사용: python tests/report/charts.py   (matplotlib 필요)"""
import gzip, json, glob, collections, datetime, os
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
plt.rcParams["font.family"] = "AppleGothic"; plt.rcParams["axes.unicode_minus"] = False
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "diagrams")

def latest(pattern):
    f = sorted(glob.glob(os.path.join(ROOT, pattern))); return f[-1] if f else None

def per_second(tag):
    """초 단위 성공/실패 수. 자정을 넘는 실행도 처리하도록 날짜까지 포함해 파싱한다."""
    ok = collections.Counter(); bad = collections.Counter()
    with gzip.open(latest(f"evidence/load/{tag}/*-raw.json.gz"), "rt") as f:
        for line in f:
            try: o = json.loads(line)
            except Exception: continue
            if o.get("type") != "Point" or o.get("metric") != "http_reqs": continue
            t = datetime.datetime.strptime(o["data"]["time"][:19], "%Y-%m-%dT%H:%M:%S")
            (ok if o["data"]["tags"].get("status") == "200" else bad)[t] += 1
    secs = sorted(set(ok) | set(bad)); t0 = secs[0]
    x = [int((s - t0).total_seconds()) for s in secs]
    return x, [ok[s] for s in secs], [bad[s] for s in secs], t0

def s1_chart():
    fig, axes = plt.subplots(2, 1, figsize=(10, 5.2), sharex=True)
    for ax, tag, title, kill in [(axes[0], "s1-before", "개선 전: replicas 1, 축출 유예 300초", "23:41:04"), (axes[1], "s1-after", "개선 후: replicas 2 + toleration 30초 + grace 20초", "23:56:27")]:
        x, ok, bad, start = per_second(tag)
        k = int((datetime.datetime.combine(start.date(), datetime.datetime.strptime(kill, "%H:%M:%S").time()) - start).total_seconds())
        ax.fill_between(x, ok, color="#4CAF50", alpha=.7, label="성공(200)/초"); ax.fill_between(x, bad, color="#E53935", alpha=.85, label="실패/초")
        ax.axvline(k, color="k", ls="--", lw=1); ax.text(k + 3, max(ok) * .9, "agent-4 전원 차단", fontsize=9)
        ax.set_title(f"{title} — 실패 {sum(bad)}/{sum(ok)+sum(bad)} ({100*sum(bad)/(sum(ok)+sum(bad)):.1f}%)", fontsize=10); ax.set_ylabel("요청/초"); ax.legend(loc="lower right", fontsize=8)
    axes[1].set_xlabel("부하 시작 후 경과(초), 20 req/s 합성 트래픽")
    fig.tight_layout(); fig.savefig(os.path.join(OUT, "chart-s1-failover.png"), dpi=140); plt.close(fig)

def metric(tag, name, key):
    d = json.load(open(latest(f"evidence/load/{tag}/*-summary.json")))["metrics"]; return d[name][key]

def bars():
    fig, axes = plt.subplots(1, 3, figsize=(11, 3.4))
    a = axes[0]; v = [metric("cache-off", "http_req_duration", "p(95)"), metric("cache-on", "http_req_duration", "p(95)")]
    a.bar(["캐시 off", "캐시 on"], v, color=["#90A4AE", "#FBC02D"]); a.set_title("사원 조회 p95 (ms), 50 VU", fontsize=10)
    for i, y in enumerate(v): a.text(i, y, f"{y:.0f}", ha="center", va="bottom")
    a = axes[1]; v = [metric("approval-flow-v3", "approval_create_latency", "p(95)"), metric("approval-flow-v4-fixed", "approval_create_latency", "p(95)")]
    a.bar(["수정 전", "수정 후\n(원자 카운터)"], v, color=["#E57373", "#66BB6A"]); a.set_title("결재 생성 p95 (ms), 30 VU", fontsize=10)
    for i, y in enumerate(v): a.text(i, y, f"{y:.0f}", ha="center", va="bottom")
    a = axes[2]; v = [100 * metric("approval-flow-v3", "http_req_failed", "value"), 100 * metric("approval-flow-v4-fixed", "http_req_failed", "value")]
    a.bar(["수정 전", "수정 후"], v, color=["#E57373", "#66BB6A"]); a.set_title("결재 혼합 부하 오류율 (%)", fontsize=10)
    for i, y in enumerate(v): a.text(i, y, f"{y:.2f}", ha="center", va="bottom")
    fig.tight_layout(); fig.savefig(os.path.join(OUT, "chart-load-comparison.png"), dpi=140); plt.close(fig)

if __name__ == "__main__":
    s1_chart(); bars(); print("charts written to docs/diagrams/")
