namespace Kantin.Web.Kantin.Domain
{
    public static class OrderStatus
    {
        public const string MenungguPembayaran = "menunggu_pembayaran";
        public const string Dibayar = "dibayar";
        public const string Diterima = "diterima";
        public const string Disiapkan = "disiapkan";
        public const string Siap = "siap";
        public const string Selesai = "selesai";
        public const string Dibatalkan = "dibatalkan";
    }

    public static class PaymentStatus
    {
        public const string Pending = "pending";
        public const string Paid = "paid";
        public const string Expired = "expired";
        public const string Cancelled = "cancelled";
    }

    public static class PaymentMethod
    {
        public const string Qris = "qris";
        public const string Tunai = "tunai";
    }

    public static class PaymentProvider
    {
        public const string Sumopod = "sumopod";
        public const string Cash = "cash";
    }

    public static class TenantStatus
    {
        public const string Aktif = "aktif";
        public const string Nonaktif = "nonaktif";
    }

    public static class MenuStatus
    {
        public const string Tersedia = "tersedia";
        public const string Habis = "habis";
    }
}
