// 가용성 측정: 일정 속도(기본 20 req/s)로 장시간 호출하며 초 단위 성공/실패를 기록한다. 장애 주입 전후 중단 시간 계산용.
// 실행: k6 run -e BASE_URL=http://<server-ip> -e DURATION=8m -e RATE=20 tests/k6/availability.js
import http from 'k6/http';
import { check } from 'k6';
import { Counter } from 'k6/metrics';

const BASE = __ENV.BASE_URL || 'http://127.0.0.1';
export const failures = new Counter('availability_failures');

export const options = {
  scenarios: {
    steady: {
      executor: 'constant-arrival-rate',
      rate: Number(__ENV.RATE || 20), timeUnit: '1s',
      duration: __ENV.DURATION || '8m',
      preAllocatedVUs: 20, maxVUs: 60,
    },
  },
  thresholds: { http_req_failed: ['rate<0.05'] },
  tags: { test: 'availability', variant: __ENV.TAG || 'default' },
};

// 호출 대상을 번갈아 가며 각 서비스의 실제 경로를 친다 (캐시 우회 쿼리로 앱까지 도달)
const targets = [
  { name: 'employees', url: () => `${BASE}/api/employees?nocache=${Date.now()}` },
  { name: 'approvals', url: () => `${BASE}/api/approvals` },
  { name: 'pending', url: () => `${BASE}/api/processing/pending/2` },
  { name: 'notification', url: () => `${BASE}/api/notifications/status` },
];

export default function () {
  const target = targets[__ITER % targets.length];
  const res = http.get(target.url(), { tags: { name: target.name }, timeout: '5s' });
  const ok = check(res, { ok: (r) => r.status === 200 });
  if (!ok) failures.add(1, { name: target.name });
}
