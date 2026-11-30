import {
  expect,
  KODE_QR,
  MENU_A,
  MENU_B,
  mockApi,
  PAYMENT_LINK,
  test,
  TENANT_A,
  TENANT_B,
  type MockOptions,
} from './fixtures'
import type { Page } from '@playwright/test'

const MENUS = { [TENANT_A.id]: MENU_A, [TENANT_B.id]: MENU_B }
const RP = (n: string) => new RegExp(`Rp\\s?${n}`)

async function openTenantMenu(page: Page) {
  await page.goto(`/q/${KODE_QR}`)
  await page.getByRole('link', { name: TENANT_A.nama_tenant }).click()
  await expect(page.getByRole('heading', { name: TENANT_A.nama_tenant })).toBeVisible()
}

function menuItem(page: Page, nama: string) {
  return page.getByRole('listitem').filter({ hasText: nama })
}

async function addToCart(page: Page, nama: string, times = 1) {
  for (let i = 0; i < times; i++) {
    await menuItem(page, nama).getByRole('button', { name: 'Tambah', exact: true }).click()
  }
}

test.describe('UC-1 Scan QR dan pilih tenant', () => {
  test('menampilkan lokasi, nomor meja, dan daftar tenant', async ({ page }) => {
    await mockApi(page)
    await page.goto(`/q/${KODE_QR}`)

    await expect(page.getByRole('heading', { name: 'Kantin UBH' })).toBeVisible()
    await expect(page.getByText('Meja 12')).toBeVisible()
    await expect(page.getByRole('link', { name: TENANT_A.nama_tenant })).toBeVisible()
    await expect(page.getByRole('link', { name: TENANT_B.nama_tenant })).toBeVisible()
  })

  test('tenant yang nonaktif tampil tetapi tidak bisa dipilih', async ({ page }) => {
    await mockApi(page)
    await page.goto(`/q/${KODE_QR}`)

    const closed = page.getByText('Bakso Lama')
    await expect(closed).toBeVisible()
    await expect(page.getByRole('link', { name: /Bakso Lama/ })).toHaveCount(0)
  })

  test('QR yang tidak dikenali menampilkan pesan error', async ({ page }) => {
    await mockApi(page, { qrStatus: 404 })
    await page.goto('/q/SALAH')

    await expect(page.getByRole('heading', { name: 'QR tidak dikenali' })).toBeVisible()
  })
})

test.describe('UC-2 Melihat menu tenant', () => {
  test('hanya menampilkan menu dan tombol Tambah untuk menu yang tersedia', async ({ page }) => {
    await mockApi(page, { menus: MENUS })
    await openTenantMenu(page)

    await expect(menuItem(page, 'Mie Ayam')).toBeVisible()
    await expect(menuItem(page, 'Mie Ayam').getByText(RP('15\\.000'))).toBeVisible()
    await expect(menuItem(page, 'Mie Goreng').getByText('Habis')).toBeVisible()
    await expect(menuItem(page, 'Mie Goreng').getByRole('button', { name: 'Tambah', exact: true })).toHaveCount(0)
  })
})

test.describe('UC-3 Keranjang', () => {
  test('menambah item menampilkan ringkasan keranjang di bawah halaman', async ({ page }) => {
    await mockApi(page, { menus: MENUS })
    await openTenantMenu(page)

    await addToCart(page, 'Mie Ayam', 2)
    await addToCart(page, 'Bakso')

    await expect(page.getByRole('link', { name: /Lihat keranjang \(3\)/ })).toBeVisible()
    await expect(page.getByRole('link', { name: /Lihat keranjang/ })).toContainText(RP('48\\.000'))
    await expect(menuItem(page, 'Mie Ayam').getByText('2 di keranjang')).toBeVisible()
  })

  test('mengubah jumlah dan menghapus item memperbarui total', async ({ page }) => {
    await mockApi(page, { menus: MENUS })
    await openTenantMenu(page)
    await addToCart(page, 'Mie Ayam', 2)
    await addToCart(page, 'Bakso')
    await page.getByRole('link', { name: /Lihat keranjang/ }).click()

    await expect(page).toHaveURL(/\/keranjang$/)
    await page.getByRole('button', { name: 'Tambah Mie Ayam' }).click()
    await expect(page.getByLabel('Jumlah Mie Ayam')).toHaveText('3')

    await page.getByRole('button', { name: 'Kurangi Mie Ayam' }).click()
    await page.getByRole('button', { name: 'Kurangi Mie Ayam' }).click()
    await page.getByRole('button', { name: 'Kurangi Mie Ayam' }).click()
    await expect(page.getByText('Mie Ayam', { exact: true })).toHaveCount(0)

    await page.getByRole('button', { name: 'Hapus' }).click()
    await expect(page.getByText('Keranjang kosong.')).toBeVisible()
  })

  test('total keranjang sudah termasuk biaya layanan Rp 2.000', async ({ page }) => {
    await mockApi(page, { menus: MENUS })
    await openTenantMenu(page)
    await addToCart(page, 'Mie Ayam', 2)
    await addToCart(page, 'Bakso')
    await page.getByRole('link', { name: /Lihat keranjang/ }).click()

    await expect(page.getByText('Biaya layanan')).toBeVisible()
    await expect(page.locator('.summary').getByText(RP('2\\.000'))).toBeVisible()
    await expect(page.locator('.summary .total').getByText(RP('50\\.000'))).toBeVisible()
  })

  test('catatan per item tersimpan dan terkirim ke API tanpa spasi berlebih', async ({ page }) => {
    let payload: { items: { menu_id: string; jumlah: number; catatan?: string }[] } | undefined
    await mockApi(page, {
      menus: MENUS,
      onCreateOrder: (body) => {
        payload = body as typeof payload
      },
    })
    await openTenantMenu(page)
    await addToCart(page, 'Mie Ayam')
    await addToCart(page, 'Bakso')
    await page.getByRole('link', { name: /Lihat keranjang/ }).click()

    await page.getByLabel('Catatan').first().fill('  tanpa sendok  ')
    await page.getByRole('link', { name: 'Lanjut ke pembayaran' }).click()
    await page.getByRole('radio', { name: 'Tunai (bayar ke kasir)' }).check()
    await page.getByRole('button', { name: 'Bayar sekarang' }).click()

    await expect(page).toHaveURL(/\/orders\//)
    expect(payload?.items).toEqual([
      { menu_id: 'm-1', jumlah: 1, catatan: 'tanpa sendok' },
      { menu_id: 'm-2', jumlah: 1 },
    ])
  })

  test('keranjang kosong tidak bisa lanjut ke pembayaran', async ({ page }) => {
    await mockApi(page, { menus: MENUS })
    await page.goto('/keranjang')

    await expect(page.getByText('Keranjang kosong.')).toBeVisible()
    await expect(page.getByRole('link', { name: 'Lanjut ke pembayaran' })).toHaveCount(0)
  })

  test('keranjang tetap ada setelah halaman dimuat ulang', async ({ page }) => {
    await mockApi(page, { menus: MENUS })
    await openTenantMenu(page)
    await addToCart(page, 'Bakso', 2)

    await page.reload()
    await expect(page.getByRole('link', { name: /Lihat keranjang \(2\)/ })).toBeVisible()
  })

  test('tidak bisa menambah item dari tenant lain ketika keranjang sudah berisi', async ({ page }) => {
    await mockApi(page, { menus: MENUS })
    await openTenantMenu(page)
    await addToCart(page, 'Mie Ayam')

    await page.goto(`/q/${KODE_QR}`)
    await page.getByRole('link', { name: TENANT_B.nama_tenant }).click()
    await expect(page.getByRole('heading', { name: TENANT_B.nama_tenant })).toBeVisible()
    await addToCart(page, 'Es Teh')

    await expect(page.getByRole('alert')).toContainText('tenant lain')
    await expect(page.getByRole('link', { name: /Lihat keranjang/ })).toHaveCount(0)
  })
})

test.describe('UC-4 Pembayaran', () => {
  async function cartReadyForPayment(page: Page, opts: MockOptions = {}) {
    await mockApi(page, { menus: MENUS, ...opts })
    await openTenantMenu(page)
    await addToCart(page, 'Mie Ayam', 2)
    await addToCart(page, 'Bakso')
    await page.getByRole('link', { name: /Lihat keranjang/ }).click()
    await page.getByRole('link', { name: 'Lanjut ke pembayaran' }).click()
    await expect(page.getByRole('heading', { name: 'Pembayaran' })).toBeVisible()
  }

  test('default pilihan: antar ke meja dan QRIS', async ({ page }) => {
    await cartReadyForPayment(page)

    await expect(page.getByRole('radio', { name: 'Antar ke meja' })).toBeChecked()
    await expect(page.getByRole('radio', { name: 'QRIS' })).toBeChecked()
    await expect(page.getByText(RP('50\\.000'))).toBeVisible()
  })

  test('QRIS mengirim pesanan ke API lalu mengarahkan ke payment link', async ({ page }) => {
    let payload: Record<string, unknown> | undefined
    await mockApi(page, {
      menus: MENUS,
      onCreateOrder: (body) => {
        payload = body as Record<string, unknown>
      },
    })
    await page.route(`${PAYMENT_LINK}*`, (route) =>
      route.fulfill({ status: 200, contentType: 'text/html', body: '<h1>Sumopod</h1>' }),
    )
    await openTenantMenu(page)
    await addToCart(page, 'Mie Ayam', 2)
    await addToCart(page, 'Bakso')
    await page.getByRole('link', { name: /Lihat keranjang/ }).click()
    await page.getByRole('link', { name: 'Lanjut ke pembayaran' }).click()
    await page.getByRole('button', { name: 'Bayar sekarang' }).click()

    await expect(page).toHaveURL(new RegExp(PAYMENT_LINK.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&')))
    expect(payload).toMatchObject({
      kode_qr: KODE_QR,
      tenant_id: TENANT_A.id,
      metode_ambil: 'nomor_meja',
      metode_pembayaran: 'qris',
    })
  })

  test('tunai tidak mengarahkan ke payment gateway dan langsung ke konfirmasi', async ({ page }) => {
    await cartReadyForPayment(page)
    await page.getByRole('radio', { name: 'Tunai (bayar ke kasir)' }).check()
    await page.getByRole('button', { name: 'Bayar sekarang' }).click()

    await expect(page).toHaveURL(/\/orders\/%23KU-250515-001$/)
    await expect(page.getByRole('heading', { name: 'Pesanan #KU-250515-001' })).toBeVisible()
  })

  test('kegagalan API menampilkan error dan keranjang tetap tersimpan', async ({ page }) => {
    await cartReadyForPayment(page, { orderStatus: 500 })
    await page.getByRole('button', { name: 'Bayar sekarang' }).click()

    await expect(page.getByRole('alert')).toContainText('Pesanan gagal dibuat')
    await expect(page.getByRole('button', { name: 'Bayar sekarang' })).toBeEnabled()

    await page.goto('/keranjang')
    await expect(page.getByRole('heading', { name: 'Keranjang' })).toBeVisible()
    await expect(page.getByText('Keranjang kosong.')).toHaveCount(0)
  })

  test('mengambil sendiri dan metode e-wallet dikirim ke API', async ({ page }) => {
    let payload: Record<string, unknown> | undefined
    await page.route(`${PAYMENT_LINK}*`, (route) => route.fulfill({ status: 200, body: 'ok' }))
    await cartReadyForPayment(page, {
      onCreateOrder: (body) => {
        payload = body as Record<string, unknown>
      },
    })
    await page.getByRole('radio', { name: 'Ambil sendiri' }).check()
    await page.getByRole('radio', { name: 'E-Wallet' }).check()
    await page.getByRole('button', { name: 'Bayar sekarang' }).click()

    await expect.poll(() => payload?.metode_ambil).toBe('ambil_sendiri')
    expect(payload?.metode_pembayaran).toBe('ewallet')
  })
})

test.describe('UC-5 Konfirmasi pesanan', () => {
  test('menampilkan status, total, dan estimasi waktu saat pembayaran diterima', async ({ page }) => {
    await mockApi(page)
    await page.goto('/orders/%23KU-250515-001')

    await expect(page.getByRole('heading', { name: 'Pesanan #KU-250515-001' })).toBeVisible()
    await expect(page.getByText('Pembayaran diterima')).toBeVisible()
    await expect(page.getByText('Perkiraan siap 15–20 menit.')).toBeVisible()
  })

  test('pembayaran yang dibatalkan memberi tahu pelanggan', async ({ page }) => {
    await mockApi(page)
    await page.goto('/orders/%23KU-250515-001?status=cancel')

    await expect(page.getByRole('alert')).toContainText('Pembayaran dibatalkan')
  })

  test('nomor pesanan tidak ditemukan menampilkan pesan error', async ({ page }) => {
    await mockApi(page, { orderLookupStatus: 404 })
    await page.goto('/orders/UNKNOWN')

    await expect(page.getByRole('heading', { name: 'Pesanan tidak ditemukan' })).toBeVisible()
  })
})
