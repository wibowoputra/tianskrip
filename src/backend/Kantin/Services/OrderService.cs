using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Data;
using Kantin.Web.Kantin.Domain;
using Kantin.Web.Kantin.Payments;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace Kantin.Web.Kantin.Services
{
    public class OrderService
    {
        public const int BiayaLayanan = 2000;

        private static readonly HashSet<string> MetodeAmbilValid = new() { "nomor_meja", "ambil_sendiri" };
        private static readonly HashSet<string> MetodePembayaranValid = new() { PaymentMethod.Qris, PaymentMethod.Tunai };

        private readonly KantinDbContext _db;
        private readonly SumopodClient _sumopod;
        private readonly KantinOptions _options;

        public OrderService(KantinDbContext db, SumopodClient sumopod, IOptions<KantinOptions> options)
        {
            _db = db;
            _sumopod = sumopod;
            _options = options.Value;
        }

        public async Task<Meja> ResolveQrAsync(string kodeQr, CancellationToken ct)
        {
            var meja = await _db.Meja.AsNoTracking().FirstOrDefaultAsync(m => m.KodeQr == kodeQr, ct);
            return meja ?? throw new KantinException(404, "QR tidak dikenali");
        }

        public async Task<Pesanan> CreateOrderAsync(
            string kodeQr,
            Guid tenantId,
            IReadOnlyList<OrderItemInput> items,
            string metodeAmbil,
            string metodePembayaran,
            CancellationToken ct)
        {
            if (items.Count == 0 || items.Any(i => i.Jumlah <= 0))
            {
                throw new KantinException(400, "Item pesanan tidak valid");
            }
            if (!MetodeAmbilValid.Contains(metodeAmbil))
            {
                throw new KantinException(400, "metode_ambil tidak valid");
            }
            if (!MetodePembayaranValid.Contains(metodePembayaran))
            {
                throw new KantinException(400, "metode_pembayaran tidak valid");
            }

            var meja = await ResolveQrAsync(kodeQr, ct);

            var tenant = await _db.Tenant.AsNoTracking()
                .FirstOrDefaultAsync(t => t.Id == tenantId && t.LokasiId == meja.LokasiId && t.DeletedAt == null, ct)
                ?? throw new KantinException(404, "Tenant tidak ditemukan di lokasi ini");
            if (tenant.Status != TenantStatus.Aktif)
            {
                throw new KantinException(422, "Tenant sedang tidak aktif");
            }

            var menuIds = items.Select(i => i.MenuId).Distinct().ToList();
            var menus = await _db.Menu.AsNoTracking()
                .Where(m => m.TenantId == tenantId && menuIds.Contains(m.Id))
                .ToListAsync(ct);
            if (menus.Count != menuIds.Count)
            {
                throw new KantinException(422, "Ada menu yang tidak termasuk tenant ini");
            }
            if (menus.Any(m => m.Status != MenuStatus.Tersedia))
            {
                throw new KantinException(422, "Ada menu yang habis");
            }

            var now = DateTimeOffset.UtcNow;
            var nomor = $"KU-{now:yyMMdd}-{Random.Shared.Next(0, 1_000_000):D6}";

            var details = items.Select(i =>
            {
                var menu = menus.First(m => m.Id == i.MenuId);
                return new DetailPesanan
                {
                    Id = Guid.NewGuid(),
                    MenuId = menu.Id,
                    Jumlah = i.Jumlah,
                    HargaSatuan = menu.Harga,
                    Subtotal = menu.Harga * i.Jumlah,
                    Catatan = i.Catatan,
                    CreatedAt = now,
                    UpdatedAt = now,
                };
            }).ToList();

            var total = details.Sum(d => d.Subtotal) + BiayaLayanan;

            var pesanan = new Pesanan
            {
                Id = Guid.NewGuid(),
                NomorPesanan = nomor,
                MejaId = metodeAmbil == "nomor_meja" ? meja.Id : null,
                TenantId = tenantId,
                TanggalPesanan = now,
                TipePenyajian = metodeAmbil == "nomor_meja" ? "di_tempat" : "ambil_sendiri",
                MetodeAmbil = metodeAmbil,
                StatusPesanan = OrderStatus.MenungguPembayaran,
                BiayaLayanan = BiayaLayanan,
                TotalHarga = total,
                Details = details,
                CreatedAt = now,
                UpdatedAt = now,
            };

            var pembayaran = new Pembayaran
            {
                Id = Guid.NewGuid(),
                PesananId = pesanan.Id,
                MetodePembayaran = metodePembayaran,
                TotalBayar = total,
                StatusPembayaran = PaymentStatus.Pending,
                Provider = metodePembayaran == PaymentMethod.Qris ? PaymentProvider.Sumopod : PaymentProvider.Cash,
                CreatedAt = now,
                UpdatedAt = now,
            };

            if (metodePembayaran == PaymentMethod.Qris)
            {
                var returnBase = $"{_options.CustomerWebBaseUrl.TrimEnd('/')}/orders/{nomor}";
                var payment = await _sumopod.CreatePaymentAsync(
                    new SumopodPaymentRequest(nomor, total, $"{returnBase}?status=success", $"{returnBase}?status=cancel"),
                    ct);
                pembayaran.ProviderPaymentId = payment.PaymentId;
                pembayaran.PaymentLinkUrl = payment.PaymentLinkUrl;
            }

            pesanan.Pembayaran = pembayaran;
            _db.Pesanan.Add(pesanan);
            await _db.SaveChangesAsync(ct);
            return pesanan;
        }

        public async Task<Pesanan> GetOrderAsync(string nomorPesanan, CancellationToken ct)
        {
            return await _db.Pesanan.AsNoTracking()
                .Include(p => p.Details)
                .Include(p => p.Pembayaran)
                .FirstOrDefaultAsync(p => p.NomorPesanan == nomorPesanan, ct)
                ?? throw new KantinException(404, "Pesanan tidak ditemukan");
        }

        public async Task ApplyPaymentStatusAsync(string nomorPesanan, string providerStatus, string? providerPaymentId, CancellationToken ct)
        {
            var pesanan = await _db.Pesanan
                .Include(p => p.Pembayaran)
                .FirstOrDefaultAsync(p => p.NomorPesanan == nomorPesanan, ct)
                ?? throw new KantinException(404, "Pesanan tidak ditemukan");

            var pembayaran = pesanan.Pembayaran
                ?? throw new KantinException(404, "Data pembayaran tidak ditemukan");

            if (providerPaymentId is not null && pembayaran.ProviderPaymentId is not null
                && providerPaymentId != pembayaran.ProviderPaymentId)
            {
                throw new KantinException(409, "payment_id tidak cocok dengan pesanan");
            }

            var now = DateTimeOffset.UtcNow;
            var target = providerStatus.ToLowerInvariant() switch
            {
                "paid" => PaymentStatus.Paid,
                "expired" => PaymentStatus.Expired,
                "cancelled" or "canceled" => PaymentStatus.Cancelled,
                _ => null,
            };
            if (target is null || pembayaran.StatusPembayaran != PaymentStatus.Pending)
            {
                return;
            }

            pembayaran.StatusPembayaran = target;
            pembayaran.UpdatedAt = now;
            if (target == PaymentStatus.Paid)
            {
                pembayaran.WaktuPembayaran = now;
                pesanan.StatusPesanan = OrderStatus.Dibayar;
            }
            else
            {
                pesanan.StatusPesanan = OrderStatus.Dibatalkan;
            }
            pesanan.UpdatedAt = now;

            await _db.SaveChangesAsync(ct);
        }
    }

    public record OrderItemInput(Guid MenuId, int Jumlah, string? Catatan);
}
