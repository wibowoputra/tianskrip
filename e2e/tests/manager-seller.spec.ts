import { test, expect } from '@playwright/test';

// Endpoint penjual (/seller/*) dan pengelola (/manager/*) belum diimplementasi di src/backend/Kantin.
test.describe('Penjual dan pengelola', () => {
  test.fixme('POST /api/v1/auth/login penjual dengan kredensial valid', async () => {});
  test.fixme('GET /api/v1/seller/orders hanya menampilkan pesanan status dibayar', async () => {});
  test.fixme('GET /api/v1/manager/dashboard menolak akses tanpa login', async () => {});
});
