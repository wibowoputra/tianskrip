export type TenantStatus = 'aktif' | 'nonaktif'
export type MenuStatus = 'tersedia' | 'habis'
export type MetodeAmbil = 'nomor_meja' | 'ambil_sendiri'
export type MetodePembayaran = 'qris' | 'ewallet' | 'kartu' | 'tunai'

export interface Lokasi {
  id: string
  nama_lokasi: string
  alamat: string
}

export interface Meja {
  id: string
  nomor_meja: string
}

export interface Tenant {
  id: string
  nama_tenant: string
  status: TenantStatus
}

export interface QrResolveResponse {
  lokasi: Lokasi
  meja: Meja
  tenants: Tenant[]
}

export interface Menu {
  id: string
  nama_menu: string
  deskripsi: string
  harga: number
  kategori: string
  status: MenuStatus
}

export interface CreateOrderRequest {
  kode_qr: string
  tenant_id: string
  items: { menu_id: string; jumlah: number; catatan?: string }[]
  metode_ambil: MetodeAmbil
  metode_pembayaran: MetodePembayaran
}

export interface OrderResponse {
  nomor_pesanan: string
  status_pesanan: string
  total_harga: number
  pembayaran: {
    status_pembayaran: string
    payment_link_url: string | null
    expires_at?: string
  }
}

export interface TenantNavState {
  tenantName: string
  nomorMeja: string
  namaLokasi: string
}
