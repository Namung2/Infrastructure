// 사원 목록 조회(읽기) 부하. 캐시 on/off 비교용.
// 실행: k6 run -e BASE_URL=http://<server-ip> -e TAG=cache-on tests/k6/employees-read.js
import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend } from 'k6/metrics';

const BASE = __ENV.BASE_URL || 'http://127.0.0.1';
const NOCACHE = __ENV.NOCACHE === '1';            // 1 이면 요청마다 다른 쿼리로 캐시를 우회
export const cacheHit = new Rate('cache_hit');
export const latency = new Trend('employees_latency', true);

export const options = {
  scenarios: {
    ramp: {
      executor: 'ramping-vus',
      startVUs: 5,
      stages: [
        { duration: '30s', target: 20 },
        { duration: '30s', target: 50 },
        { duration: '60s', target: 50 },
        { duration: '15s', target: 0 },
      ],
      gracefulRampDown: '10s',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<500'],
  },
  tags: { test: 'employees-read', variant: __ENV.TAG || 'default' },
};

export default function () {
  const url = NOCACHE ? `${BASE}/api/employees?nocache=${__VU}-${__ITER}` : `${BASE}/api/employees`;
  const res = http.get(url, { tags: { name: 'GET /api/employees' } });
  latency.add(res.timings.duration);
  const xc = res.headers['X-Cache-Status'] || '';
  cacheHit.add(xc === 'HIT');
  check(res, {
    'status 200': (r) => r.status === 200,
    'has employees': (r) => r.body && r.body.length > 2,
  });
  sleep(0.2);
}
