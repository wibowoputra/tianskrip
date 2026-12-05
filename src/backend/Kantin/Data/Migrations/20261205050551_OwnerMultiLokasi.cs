using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Kantin.Web.Kantin.Data.Migrations
{
    /// <inheritdoc />
    public partial class OwnerMultiLokasi : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_pemilik_kantin_lokasi_LokasiId",
                table: "pemilik_kantin");

            migrationBuilder.DropIndex(
                name: "IX_pemilik_kantin_LokasiId",
                table: "pemilik_kantin");

            migrationBuilder.DropColumn(
                name: "LokasiId",
                table: "pemilik_kantin");

            migrationBuilder.AddColumn<string>(
                name: "NamaPemilik",
                table: "pemilik_kantin",
                type: "character varying(100)",
                maxLength: 100,
                nullable: false,
                defaultValue: "");

            migrationBuilder.CreateTable(
                name: "pemilik_lokasi",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    PemilikKantinId = table.Column<Guid>(type: "uuid", nullable: false),
                    LokasiId = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_pemilik_lokasi", x => x.Id);
                    table.ForeignKey(
                        name: "FK_pemilik_lokasi_lokasi_LokasiId",
                        column: x => x.LokasiId,
                        principalTable: "lokasi",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_pemilik_lokasi_pemilik_kantin_PemilikKantinId",
                        column: x => x.PemilikKantinId,
                        principalTable: "pemilik_kantin",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_pemilik_lokasi_LokasiId",
                table: "pemilik_lokasi",
                column: "LokasiId");

            migrationBuilder.CreateIndex(
                name: "IX_pemilik_lokasi_PemilikKantinId_LokasiId",
                table: "pemilik_lokasi",
                columns: new[] { "PemilikKantinId", "LokasiId" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "pemilik_lokasi");

            migrationBuilder.DropColumn(
                name: "NamaPemilik",
                table: "pemilik_kantin");

            migrationBuilder.AddColumn<Guid>(
                name: "LokasiId",
                table: "pemilik_kantin",
                type: "uuid",
                nullable: false,
                defaultValue: new Guid("00000000-0000-0000-0000-000000000000"));

            migrationBuilder.CreateIndex(
                name: "IX_pemilik_kantin_LokasiId",
                table: "pemilik_kantin",
                column: "LokasiId");

            migrationBuilder.AddForeignKey(
                name: "FK_pemilik_kantin_lokasi_LokasiId",
                table: "pemilik_kantin",
                column: "LokasiId",
                principalTable: "lokasi",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }
    }
}
