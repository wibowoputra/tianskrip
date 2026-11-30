import { test as base, expect, type Page, type Route } from '@playwright/test'

export const KODE_QR = '7F82K9X'
export const LOKASI = { id: 'lok-1', nama_lokasi: 'Kantin UBH', alamat: 'Bekasi' }
export const MEJA = { id: 'meja-12', nomor_meja: '12' }

export const TENANT_A = { id: 'ten-a', nama_tenant: 'Warung Mie', status: 'aktif' }
export const TENANT_B = { id: 'ten-b', nama_tenant: 'Kedai Kopi', status: 'aktif' }
export const TENANT_TUTUP = { id: 'ten-c', nama_tenant: 'Bakso Lama', status: 'nonaktif' }

export const MENU_A = [
  { id: 'm-1', nama_menu: 'Mie Ayam', deskripsi: 'Mie kuah', harga: 15000, kategori: 'Makanan', status: 'tersedia' },
  { id: 'm-2', nama_menu: 'Bakso', deskripsi: '', harga: 18000, kategori: 'Makanan', status: 'tersedia' },
  { id: 'm-3', nama_menu: 'Mie Goreng', deskripsi: '', harga: 16000, kategori: 'Makanan', status: 'habis' },
]

export const MENU_B = [
  { id: 'k-1', nama_menu: 'Es Teh', deskripsi: '', harga: 5000, kategori: 'Minuman', status: 'tersedia' },
]

export const QR_RESPONSE = {
  lokasi: LOKASI,
  meja: MEJA,
  tenants: [TENANT_A, TENANT_B, TENANT_TUTUP],
}

export interface MockOptions {
  qrStatus?: number
  menus?: Record<string, unknown[]>
  orderStatus?: number
  orderLookupStatus?: number
  orderResponse?: (body: unknown) => unknown
  onCreateOrder?: (body: unknown) => void
}

export async function mockApi(page: Page, opts: MockOptions = {}) {
  await page.route('**/api/v1/**', async (route: Route) => {
    const req = route.request()
    const url = new URL(req.url())
    const path = url.pathname

    const qrMatch = path.match(/^\/api\/v1\/qr\/([^/]+)$/)
    if (qrMatch && req.method() === 'GET') {
      if (opts.qrStatus && opts.qrStatus !== 200) {
        return route.fulfill({ status: opts.qrStatus, json: { message: 'not found' } })
      }
      return route.fulfill({ status: 200, json: QR_RESPONSE })
    }

    const menuMatch = path.match(/^\/api\/v1\/tenants\/([^/]+)\/menus$/)
    if (menuMatch && req.method() === 'GET') {
      const menus = opts.menus?.[menuMatch[1]] ?? []
      return route.fulfill({ status: 200, json: menus })
    }

    if (path === '/api/v1/orders' && req.method() === 'POST') {
      const body = req.postDataJSON()
      opts.onCreateOrder?.(body)
      if (opts.orderStatus && opts.orderStatus !== 200) {
        return route.fulfill({ status: opts.orderStatus, json: { message: 'error' } })
      }
      const response = opts.orderResponse?.(body) ?? defaultOrder(body)
      return route.fulfill({ status: 200, json: response })
    }

    const orderMatch = path.match(/^\/api\/v1\/orders\/([^/]+)$/)
    if (orderMatch && req.method() === 'GET') {
      if (opts.orderLookupStatus && opts.orderLookupStatus !== 200) {
        return route.fulfill({ status: opts.orderLookupStatus, json: { message: 'not found' } })
      }
      return route.fulfill({
        status: 200,
        json: {
          nomor_pesanan: decodeURIComponent(orderMatch[1]),
          status_pesanan: 'dibayar',
          total_harga: 35000,
          pembayaran: { status_pembayaran: 'paid', payment_link_url: null },
        },
      })
    }

    return route.fulfill({ status: 404, json: { message: 'unmocked' } })
  })
}

export const PAYMENT_LINK = 'https://pay.sumopod.com/pay/uuid'

function defaultOrder(body: unknown) {
  const b = body as { metode_pembayaran: string }
  const online = b.metode_pembayaran !== 'tunai'
  return {
    nomor_pesanan: '#KU-250515-001',
    status_pesanan: 'menunggu_pembayaran',
    total_harga: 50000,
    pembayaran: {
      status_pembayaran: 'pending',
      payment_link_url: online ? PAYMENT_LINK : null,
      expires_at: '2026-01-01T12:00:00Z',
    },
  }
}

export const test = base

export { expect }
