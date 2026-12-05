import http from 'k6/http';
import { check, sleep } from 'k6';

// export const options = {
//     scenarios: {
//         stress_test: {
//             executor: 'ramping-arrival-rate',
//             startRate: 100, // awal 100 request/detik
//             timeUnit: '1s',
//             preAllocatedVUs: 200, // VU awal
//             maxVUs: 1000, // max VU
//             stages: [
//                 { target: 1000, duration: '2m' },   // naik ke 5k rps
//                 { target: 5000, duration: '2m' },  // naik ke 10k rps
//                 { target: 8000, duration: '2m' },  // naik ke 15k rps
//                 { target: 10000, duration: '2m' },  // naik ke 20k rps
//                 { target: 0, duration: '1m' },      // turun
//             ],
//         },
//     },
// };
// export const options = {
//     scenarios: {
//         stress_test: {
//             executor: 'ramping-arrival-rate',
//             startRate: 100, // mulai pelan
//             timeUnit: '1s',
//             preAllocatedVUs: 100,
//             maxVUs: 1000, // jangan terlalu tinggi dulu
//             stages: [
//                 { target: 1000, duration: '2m' },  // 1k rps
//                 { target: 2000, duration: '2m' },  // 2k rps
//                 { target: 3000, duration: '2m' },  // 3k rps
//                 { target: 4000, duration: '2m' },  // 4k rps
//                 { target: 5000, duration: '2m' },  // 5k rps (target)
//                 { target: 0, duration: '1m' },     // cooldown
//             ],
//         },
//     },
// };

export const options = {
    scenarios: {
        stress_test: {
            executor: 'ramping-vus',
            startVUs: 10,
            stages: [
                { duration: '2m', target: 20 },
                { duration: '2m', target: 40 },
                { duration: '2m', target: 60 },
                { duration: '2m', target: 80 },
                { duration: '2m', target: 100 },
            ]
        },
    },
};

const BASE_URL = 'http://10.126.6.84:8080/evcs/v2/searchChrgPontByQrCode';

export default function () {
    const payload = JSON.stringify({"apiId":"HSN-EVCS-3001","physRef":"9208","evId":"13763"});

    const params = {
        headers: {
            'Content-Type': 'application/json',
        },
        timeout: '5s', // penting biar gak nunggu kelamaan
    };

    const res = http.post(BASE_URL, payload, params);

    check(res, {
        'status is 200': (r) => r.status === 200,
    });

    sleep(0.001); // kecil banget biar hampir tanpa delay
}
// k6 run --vus 1000 --duration 5m script.js