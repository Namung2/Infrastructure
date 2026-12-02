// 결재 혼합 부하: 사원 조회 60% / 결재 생성 20% / 대기 목록 조회 10% / 승인 10%
// 승인은 각 VU 가 직접 만든 결재만 처리한다(실제 흐름과 같고, 여러 VU 가 같은 결재를 동시에 승인하는 테스트 자체의 충돌을 없앤다).
// 결재자는 실제 사원(1~8). 승인은 자기 결재 ID 로만 하므로 같은 결재자를 공유해도 충돌하지 않는다.
// 실행: k6 run -e BASE_URL=http://<server-ip> tests/k6/approval-flow.js
import http from 'k6/http';
import { check, sleep } from 'k6';
import { Trend, Counter } from 'k6/metrics';

const BASE = __ENV.BASE_URL || 'http://127.0.0.1';
export const createLatency = new Trend('approval_create_latency', true);
export const processLatency = new Trend('approval_process_latency', true);
export const created = new Counter('approvals_created');

export const options = {
  scenarios: {
    mixed: {
      executor: 'ramping-vus',
      startVUs: 5,
      stages: [
        { duration: '30s', target: 15 },
        { duration: '30s', target: 30 },
        { duration: '60s', target: 30 },
        { duration: '15s', target: 0 },
      ],
      gracefulRampDown: '10s',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    'http_req_duration{name:GET /api/employees}': ['p(95)<500'],
    'http_req_duration{name:POST /api/approvals}': ['p(95)<1500'],
  },
  tags: { test: 'approval-flow' },
};

const headers = { 'Content-Type': 'application/json' };
const mine = []; // 이 VU 가 만든 결재 ID (승인 대기)

export default function () {
  const r = Math.random();
  if (r < 0.6) {
    const res = http.get(`${BASE}/api/employees`, { tags: { name: 'GET /api/employees' } });
    check(res, { 'employees 200': (x) => x.status === 200 });
  } else if (r < 0.8) {
    const approver = 1 + ((__VU + 1) % 8);
    const body = JSON.stringify({
      requesterId: 1 + (__VU % 8), title: `k6 ${__VU}-${__ITER}`, content: 'load test',
      steps: [{ step: 1, approverId: approver }],
    });
    const res = http.post(`${BASE}/api/approvals`, body, { headers, tags: { name: 'POST /api/approvals' } });
    createLatency.add(res.timings.duration);
    if (check(res, { 'approval 201': (x) => x.status === 201 })) {
      created.add(1);
      try { mine.push(res.json('requestId')); } catch (e) {}
    }
  } else if (r < 0.9) {
    const approver = 1 + ((__VU + 1) % 8);
    const res = http.get(`${BASE}/api/processing/pending/${approver}`, { tags: { name: 'GET /api/processing/pending' } });
    check(res, { 'pending 200': (x) => x.status === 200 });
  } else {
    const approver = 1 + ((__VU + 1) % 8);
    if (mine.length > 0) {
      const id = mine.shift();
      const res = http.post(`${BASE}/api/processing/process`,
        JSON.stringify({ requestId: id, approverId: approver, action: 'approve', comment: 'k6' }),
        { headers, tags: { name: 'POST /api/processing/process' } });
      processLatency.add(res.timings.duration);
      check(res, { 'process 200': (x) => x.status === 200 });
    }
  }
  sleep(0.3);
}
