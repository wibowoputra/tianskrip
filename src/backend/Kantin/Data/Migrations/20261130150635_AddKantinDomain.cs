using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Kantin.Web.Kantin.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddKantinDomain : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "lokasi",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    NamaLokasi = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    Alamat = table.Column<string>(type: "character varying(255)", maxLength: 255, nullable: true),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_lokasi", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "meja",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    LokasiId = table.Column<Guid>(type: "uuid", nullable: false),
                    NomorMeja = table.Column<string>(type: "character varying(10)", maxLength: 10, nullable: false),
                    KodeQr = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_meja", x => x.Id);
                    table.ForeignKey(
                        name: "FK_meja_lokasi_LokasiId",
                        column: x => x.LokasiId,
                        principalTable: "lokasi",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "tenant",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    LokasiId = table.Column<Guid>(type: "uuid", nullable: false),
                    NamaTenant = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    Status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_tenant", x => x.Id);
                    table.ForeignKey(
                        name: "FK_tenant_lokasi_LokasiId",
                        column: x => x.LokasiId,
                        principalTable: "lokasi",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "menu",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    NamaMenu = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    Deskripsi = table.Column<string>(type: "text", nullable: true),
                    Harga = table.Column<int>(type: "integer", nullable: false),
                    Kategori = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: true),
                    Status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_menu", x => x.Id);
                    table.ForeignKey(
                        name: "FK_menu_tenant_TenantId",
                        column: x => x.TenantId,
                        principalTable: "tenant",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "pesanan",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    NomorPesanan = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    MejaId = table.Column<Guid>(type: "uuid", nullable: true),
                    TenantId = table.Column<Guid>(type: "uuid", nullable: false),
                    TanggalPesanan = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    TipePenyajian = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    MetodeAmbil = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    StatusPesanan = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    BiayaLayanan = table.Column<int>(type: "integer", nullable: false),
                    TotalHarga = table.Column<int>(type: "integer", nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_pesanan", x => x.Id);
                    table.ForeignKey(
                        name: "FK_pesanan_meja_MejaId",
                        column: x => x.MejaId,
                        principalTable: "meja",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.SetNull);
                    table.ForeignKey(
                        name: "FK_pesanan_tenant_TenantId",
                        column: x => x.TenantId,
                        principalTable: "tenant",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "detail_pesanan",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    PesananId = table.Column<Guid>(type: "uuid", nullable: false),
                    MenuId = table.Column<Guid>(type: "uuid", nullable: false),
                    Jumlah = table.Column<int>(type: "integer", nullable: false),
                    HargaSatuan = table.Column<int>(type: "integer", nullable: false),
                    Subtotal = table.Column<int>(type: "integer", nullable: false),
                    Catatan = table.Column<string>(type: "character varying(255)", maxLength: 255, nullable: true),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_detail_pesanan", x => x.Id);
                    table.ForeignKey(
                        name: "FK_detail_pesanan_menu_MenuId",
                        column: x => x.MenuId,
                        principalTable: "menu",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_detail_pesanan_pesanan_PesananId",
                        column: x => x.PesananId,
                        principalTable: "pesanan",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "pembayaran",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    PesananId = table.Column<Guid>(type: "uuid", nullable: false),
                    MetodePembayaran = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    Provider = table.Column<string>(type: "character varying(30)", maxLength: 30, nullable: false),
                    ProviderPaymentId = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    TotalBayar = table.Column<int>(type: "integer", nullable: false),
                    StatusPembayaran = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    PaymentLinkUrl = table.Column<string>(type: "text", nullable: true),
                    WaktuPembayaran = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_pembayaran", x => x.Id);
                    table.ForeignKey(
                        name: "FK_pembayaran_pesanan_PesananId",
                        column: x => x.PesananId,
                        principalTable: "pesanan",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_detail_pesanan_MenuId",
                table: "detail_pesanan",
                column: "MenuId");

            migrationBuilder.CreateIndex(
                name: "IX_detail_pesanan_PesananId",
                table: "detail_pesanan",
                column: "PesananId");

            migrationBuilder.CreateIndex(
                name: "IX_meja_KodeQr",
                table: "meja",
                column: "KodeQr",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_meja_LokasiId_NomorMeja",
                table: "meja",
                columns: new[] { "LokasiId", "NomorMeja" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_menu_TenantId",
                table: "menu",
                column: "TenantId");

            migrationBuilder.CreateIndex(
                name: "IX_pembayaran_PesananId",
                table: "pembayaran",
                column: "PesananId",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_pembayaran_ProviderPaymentId",
                table: "pembayaran",
                column: "ProviderPaymentId");

            migrationBuilder.CreateIndex(
                name: "IX_pesanan_MejaId",
                table: "pesanan",
                column: "MejaId");

            migrationBuilder.CreateIndex(
                name: "IX_pesanan_NomorPesanan",
                table: "pesanan",
                column: "NomorPesanan",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_pesanan_TenantId_StatusPesanan",
                table: "pesanan",
                columns: new[] { "TenantId", "StatusPesanan" });

            migrationBuilder.CreateIndex(
                name: "IX_tenant_LokasiId",
                table: "tenant",
                column: "LokasiId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "detail_pesanan");

            migrationBuilder.DropTable(
                name: "pembayaran");

            migrationBuilder.DropTable(
                name: "menu");

            migrationBuilder.DropTable(
                name: "pesanan");

            migrationBuilder.DropTable(
                name: "meja");

            migrationBuilder.DropTable(
                name: "tenant");

            migrationBuilder.DropTable(
                name: "lokasi");
        }
    }
}
