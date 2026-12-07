import http from 'k6/http';
import { check, sleep } from 'k6';

export const options = {
  stages: [
    { duration: '30s', target: 50 },
    { duration: '1m', target: 300 },
    { duration: '30s', target: 500 },
    { duration: '30s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<2000'],
    http_req_failed: ['rate<0.01'],
  },
};

const BASE_URL = 'https://api.tese-pickup.com/v1';

export default function () {
  const res = http.get(`${BASE_URL}/productos?cafeteria_id=1`);
  check(res, {
    'respuesta valida': (r) => r.status === 200 || r.status === 401 || r.status === 404,
  });
  sleep(1);
}
