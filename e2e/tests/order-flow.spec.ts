import { test, expect, APIRequestContext } from '@playwright/test';

const KODE_QR = '7F82K9X';

async function resolveTenant(request: APIRequestContext) {
  const res = await request.get(`/api/v1/qr/${KODE_QR}`);
  expect(res.status()).toBe(200);
  const body = await res.json();
  return { body, tenantId: body.tenants[0].id as string };
}

async function listMenus(request: APIRequestContext, tenantId: string) {
  const res = await request.get(`/api/v1/tenants/${tenantId}/menus`);
  expect(res.status()).toBe(200);
  return (await res.json()) as Array<{ id: string; nama_menu: string; harga: number; status: string }>;
}

test.describe('Alur pemesanan pelanggan (QR → menu → pesan)', () => {
  test('QR valid mengembalikan lokasi, meja, dan tenant aktif', async ({ request }) => {
    const { body } = await resolveTenant(request);
    expect(body.lokasi.nama_lokasi).toBe('Kantin UBH');
    expect(body.meja.nomor_meja).toBe('12');
    expect(body.tenants.map((t: { nama_tenant: string }) => t.nama_tenant)).toContain('Warung Mie Ayam');
  });

  test('QR tidak dikenali mengembalikan 404', async ({ request }) => {
    const res = await request.get('/api/v1/qr/KODE-SALAH');
    expect(res.status()).toBe(404);
    expect((await res.json()).error).toBe('QR tidak dikenali');
  });

  test('menu tenant hanya memuat status tersedia atau habis', async ({ request }) => {
    const { tenantId } = await resolveTenant(request);
    const menus = await listMenus(request, tenantId);
    expect(menus.length).toBeGreaterThan(0);
    for (const m of menus) expect(['tersedia', 'habis']).toContain(m.status);
  });

  test('POST /orders dengan metode tunai membuat pesanan menunggu_pembayaran', async ({ request }) => {
    const { tenantId } = await resolveTenant(request);
    const menu = (await listMenus(request, tenantId)).find((m) => m.status === 'tersedia')!;

    const res = await request.post('/api/v1/orders', {
      data: {
        kode_qr: KODE_QR,
        tenant_id: tenantId,
        items: [{ menu_id: menu.id, jumlah: 2, catatan: 'tanpa sendok' }],
        metode_ambil: 'nomor_meja',
        metode_pembayaran: 'tunai',
      },
    });
    expect(res.status()).toBe(200);
    const body = await res.json();
    expect(body.nomor_pesanan).toMatch(/^KU-\d{6}-\d{6}$/);
    expect(body.status_pesanan).toBe('menunggu_pembayaran');
    expect(body.total_harga).toBe(menu.harga * 2 + 2000);
    expect(body.pembayaran.status_pembayaran).toBe('pending');

    const detail = await request.get(`/api/v1/orders/${body.nomor_pesanan}`);
    expect(detail.status()).toBe(200);
    expect((await detail.json()).items[0].catatan).toBe('tanpa sendok');
  });

  test('POST /orders menolak menu berstatus habis dengan 422', async ({ request }) => {
    const { tenantId } = await resolveTenant(request);
    const habis = (await listMenus(request, tenantId)).find((m) => m.status === 'habis')!;

    const res = await request.post('/api/v1/orders', {
      data: {
        kode_qr: KODE_QR,
        tenant_id: tenantId,
        items: [{ menu_id: habis.id, jumlah: 1 }],
        metode_ambil: 'nomor_meja',
        metode_pembayaran: 'tunai',
      },
    });
    expect(res.status()).toBe(422);
    expect((await res.json()).error).toBe('Ada menu yang habis');
  });

  test('POST /orders dengan jumlah nol ditolak 400', async ({ request }) => {
    const { tenantId } = await resolveTenant(request);
    const menu = (await listMenus(request, tenantId)).find((m) => m.status === 'tersedia')!;
    const res = await request.post('/api/v1/orders', {
      data: {
        kode_qr: KODE_QR,
        tenant_id: tenantId,
        items: [{ menu_id: menu.id, jumlah: 0 }],
        metode_ambil: 'nomor_meja',
        metode_pembayaran: 'tunai',
      },
    });
    expect(res.status()).toBe(400);
  });
});

test.describe('Alur pemesanan di browser', () => {
  test('membuka QR di Chrome menampilkan data lokasi dan tenant', async ({ page }) => {
    await page.goto(`/api/v1/qr/${KODE_QR}`);
    const text = await page.locator('body').innerText();
    expect(text).toContain('Kantin UBH');
    expect(text).toContain('Warung Mie Ayam');
  });
});
