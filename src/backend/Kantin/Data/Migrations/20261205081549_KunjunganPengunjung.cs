using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Kantin.Web.Kantin.Data.Migrations
{
    /// <inheritdoc />
    public partial class KunjunganPengunjung : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "kunjungan",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    LokasiId = table.Column<Guid>(type: "uuid", nullable: false),
                    Tanggal = table.Column<DateOnly>(type: "date", nullable: false),
                    JumlahPengunjung = table.Column<int>(type: "integer", nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_kunjungan", x => x.Id);
                    table.ForeignKey(
                        name: "FK_kunjungan_lokasi_LokasiId",
                        column: x => x.LokasiId,
                        principalTable: "lokasi",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "IX_kunjungan_LokasiId_Tanggal",
                table: "kunjungan",
                columns: new[] { "LokasiId", "Tanggal" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "kunjungan");
        }
    }
}
