using System;
using System.Collections.Generic;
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
    public class LoginRequest
    {
        [JsonPropertyName("username")] public string Username { get; set; } = "";
        [JsonPropertyName("password")] public string Password { get; set; } = "";
    }

    public class OwnerLoginRequest
    {
        [JsonPropertyName("site")] public string Site { get; set; } = "";
        [JsonPropertyName("username")] public string Username { get; set; } = "";
        [JsonPropertyName("password")] public string Password { get; set; } = "";
    }

    public class UpdateStatusRequest
    {
        [JsonPropertyName("status")] public string Status { get; set; } = "";
    }

    public class MenuRequest
    {
        [JsonPropertyName("nama_menu")] public string NamaMenu { get; set; } = "";
        [JsonPropertyName("deskripsi")] public string Deskripsi { get; set; } = "";
        [JsonPropertyName("harga")] public int Harga { get; set; }
        [JsonPropertyName("kategori")] public string Kategori { get; set; } = "";
        [JsonPropertyName("status")] public string Status { get; set; } = MenuStatus.Tersedia;
    }

    [ApiController]
    [Route("api/v1")]
    public class SellerApiController : KantinApiController
    {
        private static readonly HashSet<string> StatusPesananValid = new()
        {
            OrderStatus.Disiapkan,
            OrderStatus.Siap,
            OrderStatus.Selesai,
        };

        private static readonly string[] StatusAktifPenjual =
        {
            OrderStatus.Dibayar,
            OrderStatus.Diterima,
            OrderStatus.Disiapkan,
            OrderStatus.Siap,
        };

        private readonly KantinDbContext _db;
        private readonly SellerAuthService _auth;
        private readonly CloudscribeOwnerAuth _owners;

        public SellerApiController(KantinDbContext db, SellerAuthService auth, CloudscribeOwnerAuth owners)
        {
            _db = db;
            _auth = auth;
            _owners = owners;
        }

        [HttpPost("auth/login")]
        public Task<IActionResult> Login([FromBody] LoginRequest body) => Run(async ct =>
        {
            var token = await _auth.LoginAsync(body.Username, body.Password, ct);
            return new { access_token = token, token_type = "Bearer", expires_in = 8 * 3600 };
        });

        [HttpGet("owner/sites")]
        public Task<IActionResult> ListOwnerSites() => Run(async ct =>
        {
            var sites = await _owners.ListSitesAsync(ct);
            return sites.Select(s => new { folder = s.Folder, name = s.Name });
        });

        [HttpPost("owner/auth/login")]
        public Task<IActionResult> LoginOwner([FromBody] OwnerLoginRequest body) => Run(async ct =>
        {
            var token = await _auth.LoginPemilikAsync(body.Site, body.Username, body.Password, ct);
            return new { access_token = token, token_type = "Bearer", expires_in = 8 * 3600 };
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "penjual")]
        [HttpGet("seller/orders")]
        public Task<IActionResult> ListOrders([FromQuery] string? status) => Run(async ct =>
        {
            var tenantId = TenantId();
            var query = _db.Pesanan.AsNoTracking().Where(p => p.TenantId == tenantId);
            query = string.IsNullOrEmpty(status)
                ? query.Where(p => StatusAktifPenjual.Contains(p.StatusPesanan))
                : query.Where(p => p.StatusPesanan == status);

            return await query.OrderBy(p => p.TanggalPesanan)
                .Select(p => new { p.Id, nomor_pesanan = p.NomorPesanan, status_pesanan = p.StatusPesanan, p.TotalHarga, metode_ambil = p.MetodeAmbil, p.TanggalPesanan })
                .ToListAsync(ct);
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "penjual")]
        [HttpPost("seller/orders/{id:guid}/status")]
        public Task<IActionResult> UpdateOrderStatus(Guid id, [FromBody] UpdateStatusRequest body) => Run(async ct =>
        {
            if (!StatusPesananValid.Contains(body.Status))
            {
                throw new KantinException(400, "Status tidak valid");
            }

            var tenantId = TenantId();
            var pesanan = await _db.Pesanan.FirstOrDefaultAsync(p => p.Id == id && p.TenantId == tenantId, ct)
                ?? throw new KantinException(404, "Pesanan tidak ditemukan");

            if (pesanan.StatusPesanan is OrderStatus.MenungguPembayaran or OrderStatus.Dibatalkan)
            {
                throw new KantinException(422, "Pesanan belum dibayar atau sudah dibatalkan");
            }

            pesanan.StatusPesanan = body.Status;
            pesanan.UpdatedAt = DateTimeOffset.UtcNow;
            await _db.SaveChangesAsync(ct);
            return new { nomor_pesanan = pesanan.NomorPesanan, status_pesanan = pesanan.StatusPesanan };
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "penjual")]
        [HttpGet("seller/menus")]
        public Task<IActionResult> ListMenus() => Run(async ct =>
        {
            var tenantId = TenantId();
            return await _db.Menu.AsNoTracking()
                .Where(m => m.TenantId == tenantId)
                .OrderBy(m => m.Kategori).ThenBy(m => m.NamaMenu)
                .Select(m => new { id = m.Id, nama_menu = m.NamaMenu, deskripsi = m.Deskripsi, harga = m.Harga, kategori = m.Kategori, status = m.Status })
                .ToListAsync(ct);
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "penjual")]
        [HttpPost("seller/menus")]
        public Task<IActionResult> CreateMenu([FromBody] MenuRequest body) => Run(async ct =>
        {
            var now = DateTimeOffset.UtcNow;
            var menu = new Menu
            {
                Id = Guid.NewGuid(),
                TenantId = TenantId(),
                NamaMenu = body.NamaMenu,
                Deskripsi = body.Deskripsi,
                Harga = body.Harga,
                Kategori = body.Kategori,
                Status = body.Status,
                CreatedAt = now,
                UpdatedAt = now,
            };
            _db.Menu.Add(menu);
            await _db.SaveChangesAsync(ct);
            return new { id = menu.Id, nama_menu = menu.NamaMenu, status = menu.Status };
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "penjual")]
        [HttpPut("seller/menus/{id:guid}")]
        public Task<IActionResult> UpdateMenu(Guid id, [FromBody] MenuRequest body) => Run(async ct =>
        {
            var tenantId = TenantId();
            var menu = await _db.Menu.FirstOrDefaultAsync(m => m.Id == id && m.TenantId == tenantId, ct)
                ?? throw new KantinException(404, "Menu tidak ditemukan");
            menu.NamaMenu = body.NamaMenu;
            menu.Deskripsi = body.Deskripsi;
            menu.Harga = body.Harga;
            menu.Kategori = body.Kategori;
            menu.Status = body.Status;
            menu.UpdatedAt = DateTimeOffset.UtcNow;
            await _db.SaveChangesAsync(ct);
            return new { id = menu.Id, nama_menu = menu.NamaMenu, harga = menu.Harga, status = menu.Status };
        });

        [Authorize(AuthenticationSchemes = SellerAuthService.Scheme, Roles = "penjual")]
        [HttpDelete("seller/menus/{id:guid}")]
        public Task<IActionResult> DeleteMenu(Guid id) => Run(async ct =>
        {
            var tenantId = TenantId();
            var menu = await _db.Menu.FirstOrDefaultAsync(m => m.Id == id && m.TenantId == tenantId, ct)
                ?? throw new KantinException(404, "Menu tidak ditemukan");
            _db.Menu.Remove(menu);
            await _db.SaveChangesAsync(ct);
            return new { ok = true };
        });

        private Guid TenantId() => Guid.Parse(User.FindFirst("tenant_id")!.Value);
    }
}
