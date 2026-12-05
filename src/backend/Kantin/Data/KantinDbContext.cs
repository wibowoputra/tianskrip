using Kantin.Web.Kantin.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kantin.Web.Kantin.Data
{
    public class KantinDbContext : DbContext
    {
        public KantinDbContext(DbContextOptions<KantinDbContext> options) : base(options) { }

        public DbSet<Lokasi> Lokasi => Set<Lokasi>();
        public DbSet<Tenant> Tenant => Set<Tenant>();
        public DbSet<Meja> Meja => Set<Meja>();
        public DbSet<Menu> Menu => Set<Menu>();
        public DbSet<Pesanan> Pesanan => Set<Pesanan>();
        public DbSet<DetailPesanan> DetailPesanan => Set<DetailPesanan>();
        public DbSet<Pembayaran> Pembayaran => Set<Pembayaran>();
        public DbSet<Penjual> Penjual => Set<Penjual>();
        public DbSet<PemilikLokasi> PemilikLokasi => Set<PemilikLokasi>();
        public DbSet<Kunjungan> Kunjungan => Set<Kunjungan>();

        protected override void OnModelCreating(ModelBuilder b)
        {
            b.Entity<Lokasi>(e =>
            {
                e.ToTable("lokasi");
                e.Property(x => x.NamaLokasi).HasMaxLength(100).IsRequired();
                e.Property(x => x.Alamat).HasMaxLength(255);
                e.Property(x => x.IsUtama).HasDefaultValue(false);
            });

            b.Entity<Tenant>(e =>
            {
                e.ToTable("tenant");
                e.Property(x => x.NamaTenant).HasMaxLength(100).IsRequired();
                e.Property(x => x.Status).HasMaxLength(20).IsRequired();
                e.Property(x => x.Kategori).HasMaxLength(50).IsRequired();
                e.Property(x => x.NamaPemilik).HasMaxLength(100).IsRequired();
                e.Property(x => x.Telepon).HasMaxLength(20).IsRequired();
                e.Property(x => x.DeletedAt);
                e.HasOne<Lokasi>().WithMany().HasForeignKey(x => x.LokasiId).OnDelete(DeleteBehavior.Restrict);
                e.HasIndex(x => x.LokasiId);
            });

            b.Entity<Meja>(e =>
            {
                e.ToTable("meja");
                e.Property(x => x.NomorMeja).HasMaxLength(10).IsRequired();
                e.Property(x => x.KodeQr).HasMaxLength(20).IsRequired();
                e.HasIndex(x => x.KodeQr).IsUnique();
                e.Property(x => x.Kapasitas).HasDefaultValue(4);
                e.Property(x => x.Aktif).HasDefaultValue(true);
                e.Property(x => x.DeletedAt);
                e.HasIndex(x => new { x.LokasiId, x.NomorMeja }).IsUnique();
                e.HasOne<Lokasi>().WithMany().HasForeignKey(x => x.LokasiId).OnDelete(DeleteBehavior.Restrict);
            });

            b.Entity<Menu>(e =>
            {
                e.ToTable("menu");
                e.Property(x => x.NamaMenu).HasMaxLength(100).IsRequired();
                e.Property(x => x.Deskripsi).HasColumnType("text");
                e.Property(x => x.Kategori).HasMaxLength(50);
                e.Property(x => x.Status).HasMaxLength(20).IsRequired();
                e.HasOne<Tenant>().WithMany().HasForeignKey(x => x.TenantId).OnDelete(DeleteBehavior.Restrict);
                e.HasIndex(x => x.TenantId);
            });

            b.Entity<Pesanan>(e =>
            {
                e.ToTable("pesanan");
                e.Property(x => x.NomorPesanan).HasMaxLength(30).IsRequired();
                e.HasIndex(x => x.NomorPesanan).IsUnique();
                e.Property(x => x.TipePenyajian).HasMaxLength(20).IsRequired();
                e.Property(x => x.MetodeAmbil).HasMaxLength(20).IsRequired();
                e.Property(x => x.StatusPesanan).HasMaxLength(30).IsRequired();
                e.HasIndex(x => new { x.TenantId, x.StatusPesanan });
                e.HasOne<Meja>().WithMany().HasForeignKey(x => x.MejaId).OnDelete(DeleteBehavior.SetNull);
                e.HasOne<Tenant>().WithMany().HasForeignKey(x => x.TenantId).OnDelete(DeleteBehavior.Restrict);
                e.HasMany(x => x.Details).WithOne().HasForeignKey(d => d.PesananId).OnDelete(DeleteBehavior.Cascade);
                e.HasOne(x => x.Pembayaran).WithOne().HasForeignKey<Pembayaran>(p => p.PesananId).OnDelete(DeleteBehavior.Cascade);
            });

            b.Entity<DetailPesanan>(e =>
            {
                e.ToTable("detail_pesanan");
                e.Property(x => x.Catatan).HasMaxLength(255);
                e.HasOne<Menu>().WithMany().HasForeignKey(x => x.MenuId).OnDelete(DeleteBehavior.Restrict);
            });

            b.Entity<Penjual>(e =>
            {
                e.ToTable("penjual");
                e.Property(x => x.Username).HasMaxLength(50).IsRequired();
                e.HasIndex(x => x.Username).IsUnique();
                e.Property(x => x.PasswordHash).HasMaxLength(255).IsRequired();
                e.HasIndex(x => x.TenantId).IsUnique();
                e.HasOne<Tenant>().WithMany().HasForeignKey(x => x.TenantId).OnDelete(DeleteBehavior.Restrict);
            });

            b.Entity<PemilikLokasi>(e =>
            {
                e.ToTable("pemilik_lokasi");
                e.HasIndex(x => new { x.PemilikUserGuid, x.LokasiId }).IsUnique();
                e.HasOne<Lokasi>().WithMany().HasForeignKey(x => x.LokasiId).OnDelete(DeleteBehavior.Restrict);
            });

            b.Entity<Kunjungan>(e =>
            {
                e.ToTable("kunjungan");
                e.HasIndex(x => new { x.LokasiId, x.Tanggal }).IsUnique();
                e.HasOne<Lokasi>().WithMany().HasForeignKey(x => x.LokasiId).OnDelete(DeleteBehavior.Restrict);
            });

            b.Entity<Pembayaran>(e =>
            {
                e.ToTable("pembayaran");
                e.Property(x => x.MetodePembayaran).HasMaxLength(30).IsRequired();
                e.Property(x => x.Provider).HasMaxLength(30).IsRequired();
                e.Property(x => x.ProviderPaymentId).HasMaxLength(64);
                e.Property(x => x.StatusPembayaran).HasMaxLength(20).IsRequired();
                e.Property(x => x.PaymentLinkUrl).HasColumnType("text");
                e.HasIndex(x => x.ProviderPaymentId);
            });
        }
    }
}
