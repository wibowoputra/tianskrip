# tianskrip

Monorepo sistem pemesanan (Kantin) yang terdiri dari tiga aplikasi:


| Folder             | Teknologi                           | Fungsi                      | Port default                                     |
| ------------------ | ----------------------------------- | --------------------------- | ------------------------------------------------ |
| `src/backend`      | ASP.NET Core (.NET 10) + PostgreSQL | API dan web backend         | [http://localhost:36047](http://localhost:36047) |
| `src/web-customer` | React + Vite                        | Web untuk customer          | [http://localhost:5173](http://localhost:5173)   |
| `src/mobile-owner` | Expo / React Native                 | Aplikasi mobile untuk owner | Expo dev server                                  |


## Prasyarat

- [.NET SDK 10](https://dotnet.microsoft.com/download) (`dotnet --version` harus 10.x)
- [Node.js](https://nodejs.org/) 22 atau lebih baru, beserta npm
- PostgreSQL 14 atau lebih baru yang berjalan di `localhost:5432`
- Untuk mobile: aplikasi **Expo Go** di HP, atau Android Studio / Xcode untuk emulator

## 1. Siapkan database PostgreSQL

Backend memakai koneksi berikut (lihat `src/backend/appsettings.json` dan `appsettings.Development.json`):

```
Server=localhost;Port=5432;User Id=kantin;Password=<password>;Database=kantin
```

Buat user dan database sekali saja, misalnya lewat `psql`:

```sql
CREATE USER kantin WITH PASSWORD '<password>';
CREATE DATABASE kantin OWNER kantin;
```

Jika password di `appsettings` berbeda dengan yang Anda buat, sesuaikan salah satunya. Jangan commit password asli ke repository.

## 2. Jalankan backend

```bash
cd src/backend
npm install          # hanya untuk asset CSS (gulp), jalankan sekali
npx gulp             # build CSS tema, jalankan sekali atau setiap ada perubahan SCSS
dotnet restore
dotnet run

Cara menjalankan:
dotnet run --launch-profile dev   # atau: dotnet run
dotnet run --launch-profile stg
dotnet run --launch-profile prd
```



- Environment default adalah `Development` (sudah di-set di `Properties/launchSettings.json`).
- Buka [http://localhost:36047](http://localhost:36047). Alternatifnya, gunakan profil **Kantin.Web - Development** dari Visual Studio.
- Saat pertama kali jalan, migrasi/seed database akan dibuat sesuai konfigurasi di `Startup.cs`. Pastikan user PostgreSQL di langkah 1 sudah ada.

## 3. Jalankan web-customer

```bash
cd src/web-customer
npm install
npm run dev

Langkah berikutnya:
1. Hentikan server web-customer yang sedang jalan di port 5173 (Ctrl+C di terminalnya), lalu jalankan ulang npm run dev di src/web-customer.
2. Buka http://localhost:5173/q/7F82K9X, bukan /q/demo.
```

- Buka [http://localhost:5173](http://localhost:5173).
- Web memanggil API di `/api/v1` (lihat `src/api.ts`). Vite belum punya proxy ke backend, jadi set base URL ke backend lewat file `.env.local`:
  ```
  VITE_API_BASE_URL=http://localhost:36047/api/v1
  ```

  Restart `npm run dev` setelah membuat atau mengubah file ini.

Perintah lain:

```bash
npm run build     # type-check dan build produksi
npm run lint      # oxlint
npx playwright test   # e2e test (API di-mock, backend tidak wajib jalan)
```

## 4. Jalankan mobile-owner

```bash
cd src/mobile-owner
npm install
npx expo start
```

- Scan QR code dengan Expo Go di HP (HP dan PC harus di jaringan Wi-Fi yang sama), atau tekan `a` untuk Android emulator, `i` untuk iOS simulator, `w` untuk web.
- Perintah berguna:
  ```bash
  npx tsc --noEmit      # typecheck
  npx expo lint         # lint
  npx expo-doctor       # cek konfigurasi dependency
  ```
- Jika memakai library yang punya kode native, Expo Go tidak cukup. Gunakan development build: `npx expo run:android` atau `npx expo run:ios`.

## Urutan menjalankan semua

1. Nyalakan PostgreSQL dan pastikan database `kantin` tersedia.
2. Jalankan backend (`src/backend`, `dotnet run`).
3. Jalankan web-customer (`src/web-customer`, `npm run dev`).
4. Jalankan mobile-owner (`src/mobile-owner`, `npx expo start`) bila diperlukan.

## Troubleshooting

- **Backend gagal konek ke database**: cek PostgreSQL aktif (`pg_isready -h localhost -p 5432`), lalu cek user, password, dan nama database.
- **Port 36047 atau 5173 sudah dipakai**: hentikan proses lain, atau ubah port di `launchSettings.json` / `vite.config.ts`.
- **Web menampilkan error jaringan ke API**: pastikan `VITE_API_BASE_URL` sudah di-set dan backend sedang jalan.
- **Expo tidak bisa dibuka di HP**: pastikan jaringan sama, atau jalankan `npx expo start --tunnel`.
- **CSS tema backend tidak berubah**: jalankan ulang `npx gulp` di `src/backend`.

## MCP (opsional, untuk Claude Code)

`.mcp.json` di root mendaftarkan server `sumopod`, `playwright`, dan `postgres`. Server `postgres` membaca connection string dari environment variable `POSTGRES_URL`, sehingga tidak ada password di file. Isi variabel itu dengan format:

```
postgresql://kantin:<password>@localhost:5432/kantin
```

