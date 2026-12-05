using System;
using System.Collections.Generic;

namespace Kantin.Web.Kantin.Domain
{
    public abstract class EntityBase
    {
        public Guid Id { get; set; }
        public DateTimeOffset CreatedAt { get; set; }
        public DateTimeOffset UpdatedAt { get; set; }
    }

    public class Lokasi : EntityBase
    {
        public string NamaLokasi { get; set; } = "";
        public string Alamat { get; set; } = "";
        public bool IsUtama { get; set; }
    }

    public class Tenant : EntityBase
    {
        public Guid LokasiId { get; set; }
        public string NamaTenant { get; set; } = "";
        public string Kategori { get; set; } = "";
        public string NamaPemilik { get; set; } = "";
        public string Telepon { get; set; } = "";
        public string Status { get; set; } = TenantStatus.Aktif;
        public DateTimeOffset? DeletedAt { get; set; }
    }

    public class Meja : EntityBase
    {
        public Guid LokasiId { get; set; }
        public string NomorMeja { get; set; } = "";
        public string KodeQr { get; set; } = "";
        public int Kapasitas { get; set; } = 4;
        public bool Aktif { get; set; } = true;
        public DateTimeOffset? DeletedAt { get; set; }
    }

    public class Menu : EntityBase
    {
        public Guid TenantId { get; set; }
        public string NamaMenu { get; set; } = "";
        public string Deskripsi { get; set; } = "";
        public int Harga { get; set; }
        public string Kategori { get; set; } = "";
        public string Status { get; set; } = MenuStatus.Tersedia;
    }

    public class Penjual : EntityBase
    {
        public string Username { get; set; } = "";
        public string PasswordHash { get; set; } = "";
        public Guid TenantId { get; set; }
    }

    public class PemilikLokasi : EntityBase
    {
        public Guid PemilikUserGuid { get; set; }
        public Guid LokasiId { get; set; }
    }

    public class Kunjungan : EntityBase
    {
        public Guid LokasiId { get; set; }
        public DateOnly Tanggal { get; set; }
        public int JumlahPengunjung { get; set; }
    }

    public class Pesanan : EntityBase
    {
        public string NomorPesanan { get; set; } = "";
        public Guid? MejaId { get; set; }
        public Guid TenantId { get; set; }
        public DateTimeOffset TanggalPesanan { get; set; }
        public string TipePenyajian { get; set; } = "";
        public string MetodeAmbil { get; set; } = "";
        public string StatusPesanan { get; set; } = "";
        public int BiayaLayanan { get; set; }
        public int TotalHarga { get; set; }
        public List<DetailPesanan> Details { get; set; } = new();
        public Pembayaran? Pembayaran { get; set; }
    }

    public class DetailPesanan : EntityBase
    {
        public Guid PesananId { get; set; }
        public Guid MenuId { get; set; }
        public int Jumlah { get; set; }
        public int HargaSatuan { get; set; }
        public int Subtotal { get; set; }
        public string? Catatan { get; set; }
    }

    public class Pembayaran : EntityBase
    {
        public Guid PesananId { get; set; }
        public string MetodePembayaran { get; set; } = "";
        public string Provider { get; set; } = "";
        public string? ProviderPaymentId { get; set; }
        public int TotalBayar { get; set; }
        public string StatusPembayaran { get; set; } = "";
        public string? PaymentLinkUrl { get; set; }
        public DateTimeOffset? WaktuPembayaran { get; set; }
    }
}
