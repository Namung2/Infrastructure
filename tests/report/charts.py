#!/usr/bin/env python3
"""리포트 차트를 k6 결과 파일(evidence/load/)에서 생성한다. matplotlib 필요.
사용: python tests/report/charts.py"""
import collections
import datetime
import glob
import gzip
import json
import os

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

plt.rcParams["font.family"] = "AppleGothic"
plt.rcParams["axes.unicode_minus"] = False
plt.rcParams["font.size"] = 13  # 본문 폭으로 줄여도 읽히는 크기
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "diagrams")
TIME_FORMAT = "%Y-%m-%dT%H:%M:%S"


def latest(tag, suffix):
    return sorted(glob.glob(os.path.join(ROOT, "evidence", "load", tag, f"*-{suffix}")))[-1]


def per_second(tag):
    """초 단위 (경과 초, 성공 수, 실패 수)와 시작 시각. 날짜까지 파싱해 자정을 넘는 실행도 처리한다."""
    ok = collections.Counter()
    failed = collections.Counter()
    with gzip.open(latest(tag, "raw.json.gz"), "rt") as lines:
        for line in lines:
            try:
                point = json.loads(line)
            except ValueError:
                continue
            if point.get("type") != "Point" or point.get("metric") != "http_reqs":
                continue
            second = datetime.datetime.strptime(point["data"]["time"][:19], TIME_FORMAT)
            (ok if point["data"]["tags"].get("status") == "200" else failed)[second] += 1
    seconds = sorted(set(ok) | set(failed))
    start = seconds[0]
    elapsed = [int((s - start).total_seconds()) for s in seconds]
    return elapsed, [ok[s] for s in seconds], [failed[s] for s in seconds], start


def metric(tag, name, key):
    with open(latest(tag, "summary.json")) as summary:
        return json.load(summary)["metrics"][name][key]


def failover_chart():
    runs = [("s1-before", "개선 전: replicas 1, 축출 유예 300초", "23:41:04"),
            ("s1-after", "개선 후: replicas 2 + toleration 30초 + grace 20초", "23:56:27")]
    fig, axes = plt.subplots(2, 1, figsize=(8.4, 5.4), sharex=True)
    for ax, (tag, title, kill_time) in zip(axes, runs):
        elapsed, ok, failed, start = per_second(tag)
        kill = datetime.datetime.combine(start.date(), datetime.datetime.strptime(kill_time, "%H:%M:%S").time())
        kill_at = int((kill - start).total_seconds())
        total = sum(ok) + sum(failed)
        ax.fill_between(elapsed, ok, color="#4CAF50", alpha=.7, label="성공(200)/초")
        ax.fill_between(elapsed, failed, color="#E53935", alpha=.85, label="실패/초")
        ax.axvline(kill_at, color="k", ls="--", lw=1)
        ax.text(kill_at + 3, max(ok) * .9, "agent-4 전원 차단", fontsize=12)
        ax.set_title(f"{title} — 실패 {sum(failed)}/{total} ({100 * sum(failed) / total:.1f}%)", fontsize=13)
        ax.set_ylabel("요청/초")
        ax.legend(loc="lower right", fontsize=11)
    axes[1].set_xlabel("부하 시작 후 경과(초), 20 req/s 합성 트래픽")
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, "chart-s1-failover.png"), dpi=140)
    plt.close(fig)


def bar(ax, title, labels, values, colors, fmt):
    ax.bar(labels, values, color=colors)
    ax.set_title(title, fontsize=13, pad=10)
    ax.set_ylim(0, max(values) * 1.18)  # 막대 위 숫자가 제목에 닿지 않게
    for i, value in enumerate(values):
        ax.text(i, value, format(value, fmt), ha="center", va="bottom")


def load_chart():
    before, after = "approval-flow-v3", "approval-flow-v4-fixed"
    red, green = "#E57373", "#66BB6A"
    fig, axes = plt.subplots(1, 3, figsize=(9.6, 3.8))
    bar(axes[0], "사원 조회 p95 (ms), 50 VU", ["캐시 off", "캐시 on"],
        [metric("cache-off", "http_req_duration", "p(95)"), metric("cache-on", "http_req_duration", "p(95)")],
        ["#90A4AE", "#FBC02D"], ".0f")
    bar(axes[1], "결재 생성 p95 (ms), 30 VU", ["수정 전", "수정 후\n(원자 카운터)"],
        [metric(before, "approval_create_latency", "p(95)"), metric(after, "approval_create_latency", "p(95)")],
        [red, green], ".0f")
    bar(axes[2], "결재 혼합 부하 오류율 (%)", ["수정 전", "수정 후"],
        [100 * metric(before, "http_req_failed", "value"), 100 * metric(after, "http_req_failed", "value")],
        [red, green], ".2f")
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, "chart-load-comparison.png"), dpi=140)
    plt.close(fig)


if __name__ == "__main__":
    failover_chart()
    load_chart()
    print("charts written to docs/diagrams/")
