using System;
using System.Linq;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Domain;
using Kantin.Web.Kantin.Services;
using Microsoft.EntityFrameworkCore;

namespace Kantin.Web.Kantin.Data
{
    public static class KantinSeeder
    {
        public static async Task SeedAsync(KantinDbContext db)
        {
            await db.Database.MigrateAsync();
            if (await db.Lokasi.AnyAsync())
            {
                await SeedTenantTambahanAsync(db);
                await SeedLokasiJogloAsync(db);
                await SeedKantinUtamaAsync(db);
                return;
            }

            var now = DateTimeOffset.UtcNow;
            var lokasi = new Lokasi { Id = Guid.NewGuid(), NamaLokasi = "Kantin Utama", Alamat = "", IsUtama = true, CreatedAt = now, UpdatedAt = now };
            var tenant = new Tenant { Id = Guid.NewGuid(), LokasiId = lokasi.Id, NamaTenant = "Warung Mie Ayam", Status = TenantStatus.Aktif, CreatedAt = now, UpdatedAt = now };
            var meja = new Meja { Id = Guid.NewGuid(), LokasiId = lokasi.Id, NomorMeja = "12", KodeQr = "7F82K9X", CreatedAt = now, UpdatedAt = now };

            var menus = new[]
            {
                new Menu { Id = Guid.NewGuid(), TenantId = tenant.Id, NamaMenu = "Mie Ayam", Deskripsi = "Mie ayam kuah dengan pangsit", Harga = 15000, Kategori = "Makanan", Status = MenuStatus.Tersedia, CreatedAt = now, UpdatedAt = now },
                new Menu { Id = Guid.NewGuid(), TenantId = tenant.Id, NamaMenu = "Es Teh", Deskripsi = "Es teh manis", Harga = 5000, Kategori = "Minuman", Status = MenuStatus.Tersedia, CreatedAt = now, UpdatedAt = now },
                new Menu { Id = Guid.NewGuid(), TenantId = tenant.Id, NamaMenu = "Bakso", Deskripsi = "Bakso sapi", Harga = 18000, Kategori = "Makanan", Status = MenuStatus.Habis, CreatedAt = now, UpdatedAt = now },
            };

            db.Lokasi.Add(lokasi);
            db.Tenant.Add(tenant);
            db.Meja.Add(meja);
            db.Menu.AddRange(menus);
            await db.SaveChangesAsync();
            await SeedTenantTambahanAsync(db);
            await SeedLokasiJogloAsync(db);
        }

        private static async Task SeedKantinUtamaAsync(KantinDbContext db)
        {
            var now = DateTimeOffset.UtcNow;
            var utama = await db.Lokasi.FirstOrDefaultAsync(l => l.IsUtama)
                ?? await db.Lokasi.FirstOrDefaultAsync(l => l.NamaLokasi == "Kantin UBH" || l.NamaLokasi == "Kantin Utama");
            if (utama is null)
            {
                return;
            }

            utama.NamaLokasi = "Kantin Utama";
            utama.IsUtama = true;
            utama.UpdatedAt = now;
            await db.SaveChangesAsync();
        }

        private static readonly (string Nama, MenuSeed[] Menus)[] TenantJoglo =
        {
            ("Ayam Geprek Joglo", new[]
            {
                new MenuSeed("Ayam Geprek", "Ayam geprek sambal matah", 14000, "Makanan", MenuStatus.Tersedia),
                new MenuSeed("Es Jeruk", "Es jeruk peras", 6000, "Minuman", MenuStatus.Tersedia),
            }),
            ("Soto Pak Agus", new[]
            {
                new MenuSeed("Soto Ayam", "Soto ayam kuah kuning", 13000, "Makanan", MenuStatus.Tersedia),
            }),
        };

        private static async Task SeedLokasiJogloAsync(KantinDbContext db)
        {
            var now = DateTimeOffset.UtcNow;
            var lokasi = await db.Lokasi.FirstOrDefaultAsync(l => l.NamaLokasi == "Kantin Joglo");
            if (lokasi is null)
            {
                lokasi = new Lokasi { Id = Guid.NewGuid(), NamaLokasi = "Kantin Joglo", Alamat = "", CreatedAt = now, UpdatedAt = now };
                db.Lokasi.Add(lokasi);
                await db.SaveChangesAsync();
            }

            await SeedTenantKeLokasiAsync(db, lokasi.Id, TenantJoglo);
        }

        private record MenuSeed(string Nama, string Deskripsi, int Harga, string Kategori, string Status);

        private static readonly (string Nama, MenuSeed[] Menus)[] TenantTambahan =
        {
            ("Kedai Kopi", new[]
            {
                new MenuSeed("Kopi Susu", "Kopi susu gula aren", 8000, "Minuman", MenuStatus.Tersedia),
                new MenuSeed("Roti Bakar", "Roti bakar cokelat keju", 10000, "Makanan", MenuStatus.Tersedia),
            }),
            ("Nasi Goreng Bu Sri", new[]
            {
                new MenuSeed("Nasi Goreng Spesial", "Nasi goreng dengan telur dan ayam", 15000, "Makanan", MenuStatus.Tersedia),
                new MenuSeed("Jus Jeruk", "Jus jeruk segar", 7000, "Minuman", MenuStatus.Tersedia),
            }),
        };

        private static readonly (string Nama, string Kategori, string Pemilik, string Telepon)[] TenantBanyak =
        {
            ("Warung Mie Ayam", "Makanan Berat", "Budi Santoso", "0812 3456 7801"),
            ("Kedai Kopi", "Minuman", "Siti Rahayu", "0812 3456 7802"),
            ("Nasi Goreng Bu Sri", "Makanan Berat", "Sri Wahyuni", "0812 3456 7803"),
            ("Bakso Pak Darmo", "Makanan Berat", "Darmo Hartono", "0812 3456 7804"),
            ("Roti Bakar Cak Tono", "Camilan", "Tono Prasetyo", "0812 3456 7805"),
            ("Es Campur Segar", "Minuman", "Rina Kusuma", "0812 3456 7806"),
            ("Ayam Penyet Ibu Ani", "Makanan Berat", "Ani Lestari", "0812 3456 7807"),
            ("Gorengan Mbak Yuni", "Camilan", "Yuni Astuti", "0812 3456 7808"),
            ("Sate Ayam Pak Joko", "Makanan Berat", "Joko Widodo", "0812 3456 7809"),
            ("Jus Buah Segar", "Minuman", "Dewi Anggraini", "0812 3456 7810"),
            ("Martabak Manis Asep", "Dessert", "Asep Sunarya", "0812 3456 7811"),
            ("Kios Snack Ceria", "Camilan", "Maya Puspita", "0812 3456 7812"),
        };

        private static async Task SeedTenantBanyakAsync(KantinDbContext db)
        {
            var now = DateTimeOffset.UtcNow;
            var lokasi = await db.Lokasi.FirstAsync(l => l.NamaLokasi == "Kantin Utama");

            foreach (var (nama, kategori, pemilik, telepon) in TenantBanyak)
            {
                if (await db.Tenant.AnyAsync(t => t.LokasiId == lokasi.Id && t.NamaTenant == nama))
                {
                    continue;
                }

                db.Tenant.Add(new Tenant
                {
                    Id = Guid.NewGuid(),
                    LokasiId = lokasi.Id,
                    NamaTenant = nama,
                    Kategori = kategori,
                    NamaPemilik = pemilik,
                    Telepon = telepon,
                    Status = TenantStatus.Aktif,
                    CreatedAt = now,
                    UpdatedAt = now,
                });
            }

            await db.SaveChangesAsync();
        }

        private static async Task SeedTenantTambahanAsync(KantinDbContext db)
        {
            var lokasi = await db.Lokasi.FirstAsync(l => l.NamaLokasi == "Kantin Utama");
            await SeedTenantKeLokasiAsync(db, lokasi.Id, TenantTambahan);
            await SeedTenantBanyakAsync(db);
        }

        private static async Task SeedTenantKeLokasiAsync(KantinDbContext db, Guid lokasiId, (string Nama, MenuSeed[] Menus)[] daftar)
        {
            var now = DateTimeOffset.UtcNow;

            foreach (var (nama, menus) in daftar)
            {
                if (await db.Tenant.AnyAsync(t => t.LokasiId == lokasiId && t.NamaTenant == nama))
                {
                    continue;
                }

                var tenant = new Tenant { Id = Guid.NewGuid(), LokasiId = lokasiId, NamaTenant = nama, Status = TenantStatus.Aktif, CreatedAt = now, UpdatedAt = now };
                db.Tenant.Add(tenant);
                db.Menu.AddRange(menus.Select(m => new Menu
                {
                    Id = Guid.NewGuid(),
                    TenantId = tenant.Id,
                    NamaMenu = m.Nama,
                    Deskripsi = m.Deskripsi,
                    Harga = m.Harga,
                    Kategori = m.Kategori,
                    Status = m.Status,
                    CreatedAt = now,
                    UpdatedAt = now,
                }));
            }

            await db.SaveChangesAsync();
        }

        public static async Task SeedPemilikLokasiAsync(KantinDbContext db)
        {
            var now = DateTimeOffset.UtcNow;
            var pemilikId = await db.Database.SqlQueryRaw<Guid>(
                "select id as \"Value\" from cs_user where normalized_user_name = 'PEMILIKKANTINUBH' limit 1").FirstOrDefaultAsync();
            if (pemilikId == Guid.Empty)
            {
                return;
            }

            var lokasiIds = await db.Lokasi.Select(l => l.Id).ToListAsync();
            var sudahTerhubung = await db.PemilikLokasi
                .Where(pl => pl.PemilikUserGuid == pemilikId)
                .Select(pl => pl.LokasiId)
                .ToListAsync();

            db.PemilikLokasi.AddRange(lokasiIds.Except(sudahTerhubung).Select(id => new PemilikLokasi
            {
                Id = Guid.NewGuid(),
                PemilikUserGuid = pemilikId,
                LokasiId = id,
                CreatedAt = now,
                UpdatedAt = now,
            }));
            await db.SaveChangesAsync();
        }

        public static async Task SeedMejaTambahanAsync(KantinDbContext db)
        {
            const int target = 12;
            const string alfabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
            var now = DateTimeOffset.UtcNow;

            var lokasi = await db.Lokasi.FirstOrDefaultAsync(l => l.IsUtama);
            if (lokasi is null)
            {
                return;
            }

            var mejaAktif = await db.Meja.CountAsync(m => m.LokasiId == lokasi.Id && m.DeletedAt == null);
            if (mejaAktif >= target)
            {
                return;
            }

            var nomorTerpakai = await db.Meja.Where(m => m.LokasiId == lokasi.Id).Select(m => m.NomorMeja).ToListAsync();
            var kapasitas = new[] { 2, 4, 4, 6 };
            var nomor = 1;
            for (var i = mejaAktif; i < target; i++)
            {
                string nomorMeja;
                do
                {
                    nomorMeja = $"A{nomor:00}";
                    nomor++;
                } while (nomorTerpakai.Contains(nomorMeja));

                db.Meja.Add(new Meja
                {
                    Id = Guid.NewGuid(),
                    LokasiId = lokasi.Id,
                    NomorMeja = nomorMeja,
                    KodeQr = System.Security.Cryptography.RandomNumberGenerator.GetString(alfabet, 7),
                    Kapasitas = kapasitas[i % kapasitas.Length],
                    Aktif = true,
                    CreatedAt = now,
                    UpdatedAt = now,
                });
                nomorTerpakai.Add(nomorMeja);
            }

            await db.SaveChangesAsync();
        }

        public static async Task SeedKunjunganAsync(KantinDbContext db)
        {
            var hariIni = DateOnly.FromDateTime(DateTime.UtcNow);
            var kemarin = hariIni.AddDays(-1);
            var now = DateTimeOffset.UtcNow;

            var data = new[]
            {
                ("Kantin Utama", kemarin, 745),
                ("Kantin Utama", hariIni, 842),
                ("Kantin Joglo", kemarin, 361),
                ("Kantin Joglo", hariIni, 415),
            };

            foreach (var (nama, tanggal, jumlah) in data)
            {
                var lokasiId = await db.Lokasi.Where(l => l.NamaLokasi == nama).Select(l => l.Id).FirstOrDefaultAsync();
                if (lokasiId == Guid.Empty)
                {
                    continue;
                }

                if (await db.Kunjungan.AnyAsync(k => k.LokasiId == lokasiId && k.Tanggal == tanggal))
                {
                    continue;
                }

                db.Kunjungan.Add(new Kunjungan
                {
                    Id = Guid.NewGuid(),
                    LokasiId = lokasiId,
                    Tanggal = tanggal,
                    JumlahPengunjung = jumlah,
                    CreatedAt = now,
                    UpdatedAt = now,
                });
            }

            await db.SaveChangesAsync();
        }

        public static async Task SeedPenjualAsync(KantinDbContext db)
        {
            if (await db.Penjual.AnyAsync())
            {
                return;
            }

            var tenant = await db.Tenant.FirstAsync(t => t.NamaTenant == "Warung Mie Ayam");
            var now = DateTimeOffset.UtcNow;
            db.Penjual.Add(new Penjual
            {
                Id = Guid.NewGuid(),
                TenantId = tenant.Id,
                Username = "penjual_mie",
                PasswordHash = SellerAuthService.HashPassword("penjual123"),
                CreatedAt = now,
                UpdatedAt = now,
            });
            await db.SaveChangesAsync();
        }
    }
}
