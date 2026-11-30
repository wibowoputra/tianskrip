# Spesifikasi API dan Database — Sistem Pemesanan Kantin

Sumber: class diagram, activity diagram (versi "Bayar Online"), UI pelanggan (keranjang, pembayaran, konfirmasi), UI pengelola, dan UI POS.

## 1. Arsitektur

| Komponen | Teknologi | Pengguna |
|---|---|---|
| Backend, multi-tenant, admin | cloudscribe.Core (.NET 10, PostgreSQL) | Semua |
| Web pemesanan pelanggan | React (Vite, TypeScript) | Pembeli, diakses dari QR |
| Aplikasi pemilik toko | React Native (Expo) | Penjual / tenant |
| Dashboard pengelola | Halaman cloudscribe di WebView | Pengelola foodcourt |
| Pembayaran | Sumopod Managed Payment (sandbox) | Pembeli |

Multi-tenant: setiap data kantin terikat ke `lokasi_id`. Setiap query di backend wajib memfilter `lokasi_id` (dan `tenant_id` untuk data penjual).

## 2. Model Data (PostgreSQL)

Semua tabel memakai `id` UUID dan kolom audit `created_at`, `updated_at`.

### lokasi
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| nama_lokasi | varchar(100) | |
| alamat | varchar(255) | |

### pengelola
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| username | varchar(50) UNIQUE | |
| password_hash | varchar(255) | Hash, bukan plaintext |
| lokasi_id | uuid FK → lokasi | 1 pengelola per lokasi |

### tenant (kantin/toko)
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| lokasi_id | uuid FK → lokasi | Wajib |
| nama_tenant | varchar(100) | |
| status | varchar(20) | `aktif` / `nonaktif` |

### penjual
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| username | varchar(50) UNIQUE | |
| password_hash | varchar(255) | |
| tenant_id | uuid FK → tenant | 1 penjual per tenant |

### meja
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| lokasi_id | uuid FK → lokasi | |
| nomor_meja | varchar(10) | Unik per lokasi |
| kode_qr | varchar(20) UNIQUE | Kode pendek di QR, mis. `7F82K9X` |

### menu
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| tenant_id | uuid FK → tenant | Wajib |
| nama_menu | varchar(100) | |
| deskripsi | text | |
| harga | integer | Rupiah, tanpa desimal |
| kategori | varchar(50) | Makanan, Minuman, Snack, dll. |
| status | varchar(20) | `tersedia` / `habis` |

### pesanan
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| nomor_pesanan | varchar(30) UNIQUE | Mis. `#KU-250515-001` |
| meja_id | uuid FK → meja | Nullable jika ambil sendiri |
| tenant_id | uuid FK → tenant | |
| tanggal_pesanan | timestamptz | |
| tipe_penyajian | varchar(20) | `di_tempat` / `ambil_sendiri` |
| metode_ambil | varchar(20) | `nomor_meja` / `ambil_sendiri` |
| status_pesanan | varchar(30) | Lihat bagian 4 |
| total_harga | integer | Sudah termasuk biaya layanan |
| biaya_layanan | integer | Rp 2.000 per transaksi (dari UI) |

### detail_pesanan
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| pesanan_id | uuid FK → pesanan | |
| menu_id | uuid FK → menu | |
| jumlah | integer | > 0 |
| harga_satuan | integer | Disalin saat pesanan dibuat |
| subtotal | integer | `jumlah * harga_satuan` |
| catatan | varchar(255) | Opsional, mis. "tanpa sendok" |

### pembayaran
| Kolom | Tipe | Keterangan |
|---|---|---|
| id | uuid PK | |
| pesanan_id | uuid FK → pesanan UNIQUE | |
| metode_pembayaran | varchar(30) | `qris`, `ewallet`, `kartu`, `tunai` |
| provider | varchar(30) | `sumopod` atau `cash` |
| provider_payment_id | uuid NULL | `payment_id` dari Sumopod |
| total_bayar | integer | |
| status_pembayaran | varchar(20) | `pending`, `paid`, `expired`, `cancelled` |
| payment_link_url | text NULL | |
| waktu_pembayaran | timestamptz NULL | |

## 3. Enum

- **status_pesanan:** `menunggu_pembayaran` → `dibayar` → `diterima` → `disiapkan` → `siap` → `selesai`. Cabang: `dibatalkan`.
- **status_pembayaran:** `pending`, `paid`, `expired`, `cancelled`.

## 4. Aturan Bisnis

1. Pesanan hanya bisa dibuat jika menu berstatus `tersedia`.
2. Harga diambil dari tabel `menu` saat pesanan dibuat dan disalin ke `detail_pesanan.harga_satuan`.
3. Jika pembayaran online, status `dibayar` hanya diset oleh webhook Sumopod atau oleh penjual melalui validasi pembayaran tunai.
4. Penjual baru melihat pesanan jika statusnya `dibayar` (atau sudah tunai tervalidasi).
5. Biaya layanan Rp 2.000 per transaksi, ditambahkan ke `total_harga`.

## 5. Endpoint API

Base path: `/api/v1`. Semua respons JSON. Autentikasi pelanggan memakai `meja` (QR), penjual dan pengelola memakai login.

### 5.1 Pelanggan (publik, lewat QR)

| Method | Path | Fungsi |
|---|---|---|
| GET | `/qr/{kode_qr}` | Resolve QR → lokasi, meja, daftar tenant |
| GET | `/tenants/{tenant_id}/menus` | Menu tersedia per tenant |
| POST | `/orders` | Buat pesanan (body: `kode_qr`, `tenant_id`, `items[]`, `metode_ambil`, `metode_pembayaran`) |
| GET | `/orders/{nomor_pesanan}` | Status pesanan |
| POST | `/payments/webhook/sumopod` | Webhook dari Sumopod (tanpa login, verifikasi tanda tangan) |

Contoh `POST /orders`:
```json
{
  "kode_qr": "7F82K9X",
  "tenant_id": "uuid",
  "items": [{ "menu_id": "uuid", "jumlah": 2, "catatan": "tanpa sendok" }],
  "metode_ambil": "nomor_meja",
  "metode_pembayaran": "qris"
}
```

Respons (pembayaran online):
```json
{
  "nomor_pesanan": "#KU-250515-001",
  "status_pesanan": "menunggu_pembayaran",
  "total_harga": 25000,
  "pembayaran": {
    "status_pembayaran": "pending",
    "payment_link_url": "https://pay.sumopod.com/pay/uuid",
    "expires_at": "2026-01-01T12:00:00Z"
  }
}
```

### 5.2 Penjual (login)

| Method | Path | Fungsi |
|---|---|---|
| POST | `/auth/login` | Login penjual |
| GET | `/seller/orders?status=` | Daftar pesanan masuk |
| POST | `/seller/orders/{id}/accept` | Terima pesanan |
| POST | `/seller/orders/{id}/status` | Ubah status (`disiapkan`, `siap`, `selesai`) |
| POST | `/seller/orders/{id}/validate-cash` | Validasi pembayaran tunai |
| GET | `/seller/menus` | Kelola menu |
| POST | `/seller/menus` | Tambah menu |
| PUT | `/seller/menus/{id}` | Ubah menu / harga / status stok |
| DELETE | `/seller/menus/{id}` | Hapus menu |

### 5.3 Pengelola (login, lewat WebView cloudscribe)

| Method | Path | Fungsi |
|---|---|---|
| GET | `/manager/dashboard` | Total pengunjung per kantin |
| CRUD | `/manager/tenants` | Kelola tenant |
| CRUD | `/manager/tables` | Kelola meja, generate QR |
| GET | `/manager/reports/sales?from=&to=` | Laporan transaksi |

## 6. Integrasi Sumopod (sandbox)

**Membuat pembayaran** (dipanggil backend saat `metode_pembayaran` = `qris` atau `ewallet`):

```
POST https://api-pay-sandbox.sumopod.com/api/v1/payments
Header: X-Api-Key: <SUMOPOD_API_KEY>
Body:
{
  "order_id": "<nomor_pesanan>",
  "amount": <total_harga>,
  "currency": "IDR",
  "expires_in_hours": 1,
  "success_return_url": "<url web pelanggan>/orders/<nomor>?status=success",
  "cancel_return_url": "<url web pelanggan>/orders/<nomor>?status=cancel",
  "payment_method_type_code": "QRIS"
}
```

Respons yang disimpan: `payment_id`, `fee`, `net_amount`, `payment_link_url`, `status`, `expires_at`.

- `expires_in_hours` maksimal 24. Untuk kantin, gunakan 1 jam agar pesanan tidak menggantung.
- `payment_method_type_code` diambil dari daftar "Supported Payment Methods" di dashboard Sumopod.
- `order_id` harus unik per request. Gunakan `nomor_pesanan`.

**Webhook:** Sumopod mengirim status pembayaran ke `/api/v1/payments/webhook/sumopod`. Backend wajib:
1. Memverifikasi tanda tangan webhook (format belum tersedia di contoh; perlu dicek di dokumentasi Sumopod).
2. Mencocokkan `order_id` dengan `pesanan`.
3. Mengubah `pembayaran.status_pembayaran` dan `pesanan.status_pesanan` hanya jika status baru valid dari status sebelumnya (idempoten).

**Yang belum diketahui dan perlu dicek di dokumentasi Sumopod:**
- Format dan header tanda tangan webhook.
- Daftar event webhook dan nama field status.
- Kode `payment_method_type_code` untuk e-wallet dan kartu.

## 7. Cakupan Tahap Pertama (langkah 2)

Alur: QR → menu → keranjang → bayar → konfirmasi.
- Backend: `GET /qr/{kode}`, `GET /tenants/{id}/menus`, `POST /orders`, `GET /orders/{nomor}`, integrasi Sumopod (create), dan webhook.
- Web pelanggan: halaman Scan/Menu, Keranjang, Pembayaran, Konfirmasi.
- Di luar tahap ini: app pemilik toko, dashboard pengelola, POS, laporan.
