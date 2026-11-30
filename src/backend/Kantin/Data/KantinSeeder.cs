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
                return;
            }

            var now = DateTimeOffset.UtcNow;
            var lokasi = new Lokasi { Id = Guid.NewGuid(), NamaLokasi = "Kantin UBH", Alamat = "", CreatedAt = now, UpdatedAt = now };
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
