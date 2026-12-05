using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Data;
using Kantin.Web.Kantin.Domain;
using Kantin.Web.Kantin.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Text.Json.Serialization;

namespace Kantin.Web.Kantin.Api
{
    public class CreateOrderRequest
    {
        [JsonPropertyName("kode_qr")] public string KodeQr { get; set; } = "";
        [JsonPropertyName("tenant_id")] public Guid TenantId { get; set; }
        [JsonPropertyName("items")] public List<CreateOrderItem> Items { get; set; } = new();
        [JsonPropertyName("metode_ambil")] public string MetodeAmbil { get; set; } = "";
        [JsonPropertyName("metode_pembayaran")] public string MetodePembayaran { get; set; } = "";
    }

    public class CreateOrderItem
    {
        [JsonPropertyName("menu_id")] public Guid MenuId { get; set; }
        [JsonPropertyName("jumlah")] public int Jumlah { get; set; }
        [JsonPropertyName("catatan")] public string? Catatan { get; set; }
    }

    [ApiController]
    [Route("api/v1")]
    public class CustomerApiController : KantinApiController
    {
        private readonly KantinDbContext _db;
        private readonly OrderService _orders;

        public CustomerApiController(KantinDbContext db, OrderService orders)
        {
            _db = db;
            _orders = orders;
        }

        [HttpGet("qr/{kode}")]
        public Task<IActionResult> ResolveQr(string kode) => Run(async ct =>
        {
            var meja = await _orders.ResolveQrAsync(kode, ct);
            var lokasi = await _db.Lokasi.AsNoTracking().FirstAsync(l => l.Id == meja.LokasiId, ct);
            var tenants = await _db.Tenant.AsNoTracking()
                .Where(t => t.LokasiId == meja.LokasiId && t.DeletedAt == null)
                .Select(t => new { t.Id, t.NamaTenant, t.Status })
                .ToListAsync(ct);

            return new
            {
                lokasi = new { lokasi.Id, nama_lokasi = lokasi.NamaLokasi },
                meja = new { meja.Id, nomor_meja = meja.NomorMeja },
                tenants = tenants.Select(t => new { id = t.Id, nama_tenant = t.NamaTenant, status = t.Status }),
            };
        });

        [HttpGet("tenants/{tenantId:guid}/menus")]
        public Task<IActionResult> ListMenus(Guid tenantId) => Run(async ct =>
        {
            var menus = await _db.Menu.AsNoTracking()
                .Where(m => m.TenantId == tenantId)
                .OrderBy(m => m.Kategori).ThenBy(m => m.NamaMenu)
                .Select(m => new { m.Id, m.NamaMenu, m.Deskripsi, m.Harga, m.Kategori, m.Status })
                .ToListAsync(ct);

            return menus.Select(m => new
            {
                id = m.Id,
                nama_menu = m.NamaMenu,
                deskripsi = m.Deskripsi,
                harga = m.Harga,
                kategori = m.Kategori,
                status = m.Status,
            });
        });

        [HttpPost("orders")]
        public Task<IActionResult> CreateOrder([FromBody] CreateOrderRequest body) => Run(async ct =>
        {
            var items = body.Items.Select(i => new OrderItemInput(i.MenuId, i.Jumlah, i.Catatan)).ToList();
            var pesanan = await _orders.CreateOrderAsync(
                body.KodeQr, body.TenantId, items, body.MetodeAmbil, body.MetodePembayaran, ct);

            return new
            {
                nomor_pesanan = pesanan.NomorPesanan,
                status_pesanan = pesanan.StatusPesanan,
                total_harga = pesanan.TotalHarga,
                pembayaran = new
                {
                    status_pembayaran = pesanan.Pembayaran!.StatusPembayaran,
                    payment_link_url = pesanan.Pembayaran.PaymentLinkUrl,
                },
            };
        });

        [HttpGet("orders/{nomor}")]
        public Task<IActionResult> GetOrder(string nomor) => Run(async ct =>
        {
            var pesanan = await _orders.GetOrderAsync(nomor, ct);
            return new
            {
                nomor_pesanan = pesanan.NomorPesanan,
                status_pesanan = pesanan.StatusPesanan,
                total_harga = pesanan.TotalHarga,
                biaya_layanan = pesanan.BiayaLayanan,
                items = pesanan.Details.Select(d => new { menu_id = d.MenuId, jumlah = d.Jumlah, harga_satuan = d.HargaSatuan, subtotal = d.Subtotal, catatan = d.Catatan }),
                pembayaran = pesanan.Pembayaran is null ? null : new
                {
                    metode_pembayaran = pesanan.Pembayaran.MetodePembayaran,
                    status_pembayaran = pesanan.Pembayaran.StatusPembayaran,
                    payment_link_url = pesanan.Pembayaran.PaymentLinkUrl,
                },
            };
        });
    }
}
