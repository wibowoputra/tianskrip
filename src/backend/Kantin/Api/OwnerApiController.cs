using System;
using System.Linq;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Data;
using Kantin.Web.Kantin.Domain;
using Kantin.Web.Kantin.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Text.Json.Serialization;

namespace Kantin.Web.Kantin.Api
{
    public class OwnerTenantRequest
    {
        [JsonPropertyName("nama_tenant")] public string NamaTenant { get; set; } = "";
        [JsonPropertyName("kategori")] public string Kategori { get; set; } = "";
        [JsonPropertyName("nama_pemilik")] public string NamaPemilik { get; set; } = "";
        [JsonPropertyName("telepon")] public string Telepon { get; set; } = "";
        [JsonPropertyName("status")] public string Status { get; set; } = TenantStatus.Aktif;
    }

    public class OwnerMejaRequest
    {
        [JsonPropertyName("lokasi_id")] public Guid LokasiId { get; set; }
        [JsonPropertyName("nomor_meja")] public string NomorMeja { get; set; } = "";
        [JsonPropertyName("kapasitas")] public int Kapasitas { get; set; } = 4;
        [JsonPropertyName("aktif")] public bool Aktif { get; set; } = true;
    }

    [ApiController]
    [Route("api/v1/owner")]
    public class OwnerApiController : KantinApiController
    {
        private readonly KantinDbContext _db;

        public OwnerApiController(KantinDbContext db)
        {
            _db = db;
        }

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpGet("lokasi")]
        public Task<IActionResult> ListLokasi() => Run(async ct =>
        {
            var pemilikId = PemilikId();
            var lokasi = await _db.PemilikLokasi.AsNoTracking()
                .Where(pl => pl.PemilikUserGuid == pemilikId)
                .Join(_db.Lokasi.AsNoTracking(), pl => pl.LokasiId, l => l.Id, (pl, l) => new { l.Id, l.NamaLokasi, l.Alamat, l.IsUtama })
                .OrderByDescending(l => l.IsUtama)
                .ThenBy(l => l.NamaLokasi)
                .ToListAsync(ct);

            return lokasi.Select(l => new { id = l.Id, nama_lokasi = l.NamaLokasi, alamat = l.Alamat, is_utama = l.IsUtama });
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpGet("dashboard")]
        public Task<IActionResult> Dashboard() => Run(async ct =>
        {
            var pemilikId = PemilikId();
            var hariIni = DateOnly.FromDateTime(DateTime.UtcNow);
            var kemarin = hariIni.AddDays(-1);

            var lokasi = await _db.PemilikLokasi.AsNoTracking()
                .Where(pl => pl.PemilikUserGuid == pemilikId)
                .Join(_db.Lokasi.AsNoTracking(), pl => pl.LokasiId, l => l.Id, (pl, l) => new { l.Id, l.NamaLokasi, l.IsUtama })
                .OrderByDescending(l => l.IsUtama)
                .ThenBy(l => l.NamaLokasi)
                .ToListAsync(ct);

            var lokasiIds = lokasi.Select(l => l.Id).ToList();
            var kunjungan = await _db.Kunjungan.AsNoTracking()
                .Where(k => lokasiIds.Contains(k.LokasiId) && (k.Tanggal == hariIni || k.Tanggal == kemarin))
                .ToListAsync(ct);

            var ringkasan = lokasi.Select(l =>
            {
                var hari = kunjungan.FirstOrDefault(k => k.LokasiId == l.Id && k.Tanggal == hariIni)?.JumlahPengunjung ?? 0;
                var lalu = kunjungan.FirstOrDefault(k => k.LokasiId == l.Id && k.Tanggal == kemarin)?.JumlahPengunjung ?? 0;
                return new
                {
                    lokasi_id = l.Id,
                    nama_lokasi = l.NamaLokasi,
                    is_utama = l.IsUtama,
                    pengunjung_hari_ini = hari,
                    pengunjung_kemarin = lalu,
                    persen_perubahan = PersenPerubahan(hari, lalu),
                };
            }).ToList();

            var totalHari = ringkasan.Sum(r => r.pengunjung_hari_ini);
            var totalKemarin = ringkasan.Sum(r => r.pengunjung_kemarin);
            return new
            {
                tanggal = hariIni,
                total_pengunjung_hari_ini = totalHari,
                total_pengunjung_kemarin = totalKemarin,
                persen_perubahan = PersenPerubahan(totalHari, totalKemarin),
                lokasi = ringkasan,
            };
        });

        private static int PersenPerubahan(int sekarang, int sebelumnya) =>
            sebelumnya == 0 ? 0 : (int)Math.Round((sekarang - sebelumnya) * 100.0 / sebelumnya);

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpGet("lokasi/{lokasiId:guid}/tenants")]
        public Task<IActionResult> ListTenants(Guid lokasiId) => Run(async ct =>
        {
            await AssertLokasiMilikAsync(lokasiId, ct);
            var tenants = await _db.Tenant.AsNoTracking()
                .Where(t => t.LokasiId == lokasiId && t.DeletedAt == null)
                .OrderBy(t => t.NamaTenant)
                .ToListAsync(ct);

            return tenants.Select(TenantResponse);
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpPost("lokasi/{lokasiId:guid}/tenants")]
        public Task<IActionResult> CreateTenant(Guid lokasiId, [FromBody] OwnerTenantRequest body) => Run(async ct =>
        {
            await AssertLokasiMilikAsync(lokasiId, ct);
            ValidasiTenant(body);

            var now = DateTimeOffset.UtcNow;
            var tenant = new Tenant
            {
                Id = Guid.NewGuid(),
                LokasiId = lokasiId,
                NamaTenant = body.NamaTenant.Trim(),
                Kategori = body.Kategori.Trim(),
                NamaPemilik = body.NamaPemilik.Trim(),
                Telepon = body.Telepon.Trim(),
                Status = body.Status,
                CreatedAt = now,
                UpdatedAt = now,
            };
            _db.Tenant.Add(tenant);
            await _db.SaveChangesAsync(ct);
            return TenantResponse(tenant);
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpPut("lokasi/{lokasiId:guid}/tenants/{tenantId:guid}")]
        public Task<IActionResult> UpdateTenant(Guid lokasiId, Guid tenantId, [FromBody] OwnerTenantRequest body) => Run(async ct =>
        {
            await AssertLokasiMilikAsync(lokasiId, ct);
            ValidasiTenant(body);
            var tenant = await AmbilTenantMilikAsync(lokasiId, tenantId, ct);

            tenant.NamaTenant = body.NamaTenant.Trim();
            tenant.Kategori = body.Kategori.Trim();
            tenant.NamaPemilik = body.NamaPemilik.Trim();
            tenant.Telepon = body.Telepon.Trim();
            tenant.Status = body.Status;
            tenant.UpdatedAt = DateTimeOffset.UtcNow;
            await _db.SaveChangesAsync(ct);
            return TenantResponse(tenant);
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpDelete("lokasi/{lokasiId:guid}/tenants/{tenantId:guid}")]
        public Task<IActionResult> DeleteTenant(Guid lokasiId, Guid tenantId) => Run(async ct =>
        {
            await AssertLokasiMilikAsync(lokasiId, ct);
            var tenant = await AmbilTenantMilikAsync(lokasiId, tenantId, ct);

            var now = DateTimeOffset.UtcNow;
            tenant.DeletedAt = now;
            tenant.UpdatedAt = now;
            await _db.SaveChangesAsync(ct);
            return new { deleted = true };
        });

        private static object TenantResponse(Tenant t) => new
        {
            id = t.Id,
            lokasi_id = t.LokasiId,
            nama_tenant = t.NamaTenant,
            kategori = t.Kategori,
            nama_pemilik = t.NamaPemilik,
            telepon = t.Telepon,
            status = t.Status,
        };

        private static void ValidasiTenant(OwnerTenantRequest body)
        {
            if (string.IsNullOrWhiteSpace(body.NamaTenant) || body.NamaTenant.Trim().Length > 100)
            {
                throw new KantinException(400, "Nama tenant wajib diisi (maks 100 karakter)");
            }
            if (string.IsNullOrWhiteSpace(body.Kategori) || body.Kategori.Trim().Length > 50)
            {
                throw new KantinException(400, "Kategori wajib diisi (maks 50 karakter)");
            }
            if (string.IsNullOrWhiteSpace(body.NamaPemilik) || body.NamaPemilik.Trim().Length > 100)
            {
                throw new KantinException(400, "Nama pemilik wajib diisi (maks 100 karakter)");
            }
            if (string.IsNullOrWhiteSpace(body.Telepon) || body.Telepon.Trim().Length > 20)
            {
                throw new KantinException(400, "Telepon wajib diisi (maks 20 karakter)");
            }
            if (body.Status is not (TenantStatus.Aktif or TenantStatus.Nonaktif))
            {
                throw new KantinException(400, "Status tidak valid");
            }
        }

        private async Task<Tenant> AmbilTenantMilikAsync(Guid lokasiId, Guid tenantId, System.Threading.CancellationToken ct) =>
            await _db.Tenant.FirstOrDefaultAsync(t => t.Id == tenantId && t.LokasiId == lokasiId && t.DeletedAt == null, ct)
                ?? throw new KantinException(404, "Tenant tidak ditemukan");

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpGet("lokasi/{lokasiId:guid}/omzet")]
        public Task<IActionResult> Omzet(Guid lokasiId) => Run(async ct =>
        {
            await AssertLokasiMilikAsync(lokasiId, ct);
            var tenants = await _db.Tenant.AsNoTracking()
                .Where(t => t.LokasiId == lokasiId && t.DeletedAt == null)
                .Select(t => new { t.Id, t.NamaTenant })
                .ToListAsync(ct);

            var tenantIds = tenants.Select(t => t.Id).ToList();
            var pesananSelesai = await _db.Pesanan.AsNoTracking()
                .Where(p => tenantIds.Contains(p.TenantId)
                    && p.StatusPesanan != OrderStatus.MenungguPembayaran
                    && p.StatusPesanan != OrderStatus.Dibatalkan)
                .Select(p => new { p.TenantId, p.TotalHarga, p.TanggalPesanan })
                .ToListAsync(ct);

            var hariIni = DateTimeOffset.UtcNow.Date;
            return tenants.Select(t =>
            {
                var pesanan = pesananSelesai.Where(p => p.TenantId == t.Id).ToList();
                return new
                {
                    tenant_id = t.Id,
                    nama_tenant = t.NamaTenant,
                    jumlah_pesanan = pesanan.Count,
                    total_omzet = pesanan.Sum(p => p.TotalHarga),
                    omzet_hari_ini = pesanan.Where(p => p.TanggalPesanan.Date == hariIni).Sum(p => p.TotalHarga),
                };
            });
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpGet("meja")]
        public Task<IActionResult> ListMeja([FromQuery] string? q, [FromQuery] Guid? lokasiId) => Run(async ct =>
        {
            var pemilikId = PemilikId();
            var lokasiMilik = _db.PemilikLokasi.AsNoTracking()
                .Where(pl => pl.PemilikUserGuid == pemilikId)
                .Select(pl => pl.LokasiId);

            var query = _db.Meja.AsNoTracking()
                .Where(m => lokasiMilik.Contains(m.LokasiId) && m.DeletedAt == null);
            if (lokasiId is Guid lid)
            {
                query = query.Where(m => m.LokasiId == lid);
            }
            if (!string.IsNullOrWhiteSpace(q))
            {
                var kata = q.Trim();
                query = query.Where(m => m.NomorMeja.Contains(kata) || m.KodeQr.Contains(kata));
            }

            var daftar = await query
                .Join(_db.Lokasi.AsNoTracking(), m => m.LokasiId, l => l.Id, (m, l) => new { m, l.NamaLokasi })
                .OrderBy(x => x.m.NomorMeja)
                .ToListAsync(ct);

            return daftar.Select(x => new
            {
                id = x.m.Id,
                lokasi_id = x.m.LokasiId,
                nama_lokasi = x.NamaLokasi,
                nomor_meja = x.m.NomorMeja,
                kode_qr = x.m.KodeQr,
                kapasitas = x.m.Kapasitas,
                aktif = x.m.Aktif,
            });
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpPost("meja")]
        public Task<IActionResult> CreateMeja([FromBody] OwnerMejaRequest body) => Run(async ct =>
        {
            await AssertLokasiMilikAsync(body.LokasiId, ct);
            var nomor = ValidasiMeja(body);
            if (await _db.Meja.AnyAsync(m => m.LokasiId == body.LokasiId && m.NomorMeja == nomor, ct))
            {
                throw new KantinException(409, "Nomor meja sudah dipakai di kantin ini");
            }

            var now = DateTimeOffset.UtcNow;
            var meja = new Meja
            {
                Id = Guid.NewGuid(),
                LokasiId = body.LokasiId,
                NomorMeja = nomor,
                KodeQr = await BuatKodeQrUnikAsync(ct),
                Kapasitas = body.Kapasitas,
                Aktif = body.Aktif,
                CreatedAt = now,
                UpdatedAt = now,
            };
            _db.Meja.Add(meja);
            await _db.SaveChangesAsync(ct);
            return new { id = meja.Id, lokasi_id = meja.LokasiId, nomor_meja = meja.NomorMeja, kode_qr = meja.KodeQr, kapasitas = meja.Kapasitas, aktif = meja.Aktif };
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpPut("meja/{mejaId:guid}")]
        public Task<IActionResult> UpdateMeja(Guid mejaId, [FromBody] OwnerMejaRequest body) => Run(async ct =>
        {
            await AssertLokasiMilikAsync(body.LokasiId, ct);
            var meja = await AmbilMejaMilikAsync(mejaId, ct);
            var nomor = ValidasiMeja(body);
            if (await _db.Meja.AnyAsync(m => m.LokasiId == body.LokasiId && m.NomorMeja == nomor && m.Id != mejaId, ct))
            {
                throw new KantinException(409, "Nomor meja sudah dipakai di kantin ini");
            }

            var sekarang = DateTimeOffset.UtcNow;
            await _db.Meja.Where(m => m.Id == mejaId)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(m => m.LokasiId, body.LokasiId)
                    .SetProperty(m => m.NomorMeja, nomor)
                    .SetProperty(m => m.Kapasitas, body.Kapasitas)
                    .SetProperty(m => m.Aktif, body.Aktif)
                    .SetProperty(m => m.UpdatedAt, sekarang), ct);

            return new { id = meja.Id, lokasi_id = body.LokasiId, nomor_meja = nomor, kode_qr = meja.KodeQr, kapasitas = body.Kapasitas, aktif = body.Aktif };
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "pemilik")]
        [HttpDelete("meja/{mejaId:guid}")]
        public Task<IActionResult> DeleteMeja(Guid mejaId) => Run(async ct =>
        {
            await AmbilMejaMilikAsync(mejaId, ct);
            var now = DateTimeOffset.UtcNow;
            await _db.Meja.Where(m => m.Id == mejaId)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(m => m.DeletedAt, now)
                    .SetProperty(m => m.UpdatedAt, now), ct);
            return new { deleted = true };
        });

        private static string ValidasiMeja(OwnerMejaRequest body)
        {
            var nomor = (body.NomorMeja ?? "").Trim();
            if (nomor.Length is 0 or > 10)
            {
                throw new KantinException(400, "Nomor meja wajib diisi (maks 10 karakter)");
            }
            if (body.Kapasitas is < 1 or > 50)
            {
                throw new KantinException(400, "Kapasitas harus 1 sampai 50 orang");
            }
            return nomor;
        }

        private async Task<Meja> AmbilMejaMilikAsync(Guid mejaId, System.Threading.CancellationToken ct)
        {
            var pemilikId = PemilikId();
            var lokasiMilik = _db.PemilikLokasi.AsNoTracking()
                .Where(pl => pl.PemilikUserGuid == pemilikId)
                .Select(pl => pl.LokasiId);
            return await _db.Meja.FirstOrDefaultAsync(m => m.Id == mejaId && m.DeletedAt == null && lokasiMilik.Contains(m.LokasiId), ct)
                ?? throw new KantinException(404, "Meja tidak ditemukan");
        }

        private async Task<string> BuatKodeQrUnikAsync(System.Threading.CancellationToken ct)
        {
            const string alfabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
            while (true)
            {
                var kode = System.Security.Cryptography.RandomNumberGenerator.GetString(alfabet, 7);
                if (!await _db.Meja.AnyAsync(m => m.KodeQr == kode, ct))
                {
                    return kode;
                }
            }
        }

        private async Task AssertLokasiMilikAsync(Guid lokasiId, System.Threading.CancellationToken ct)
        {
            var pemilikId = PemilikId();
            var milik = await _db.PemilikLokasi.AnyAsync(pl => pl.PemilikUserGuid == pemilikId && pl.LokasiId == lokasiId, ct);
            if (!milik)
            {
                throw new KantinException(403, "Kantin tidak dimiliki akun ini");
            }
        }

        private Guid PemilikId() => Guid.Parse(User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)!.Value);
    }
}
