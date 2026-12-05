using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Kantin.Web.Kantin.Data.Migrations
{
    /// <inheritdoc />
    public partial class CloudscribeOwnerAuth : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_pemilik_lokasi_pemilik_kantin_PemilikKantinId",
                table: "pemilik_lokasi");

            migrationBuilder.DropTable(
                name: "pemilik_kantin");

            migrationBuilder.RenameColumn(
                name: "PemilikKantinId",
                table: "pemilik_lokasi",
                newName: "PemilikUserGuid");

            migrationBuilder.RenameIndex(
                name: "IX_pemilik_lokasi_PemilikKantinId_LokasiId",
                table: "pemilik_lokasi",
                newName: "IX_pemilik_lokasi_PemilikUserGuid_LokasiId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.RenameColumn(
                name: "PemilikUserGuid",
                table: "pemilik_lokasi",
                newName: "PemilikKantinId");

            migrationBuilder.RenameIndex(
                name: "IX_pemilik_lokasi_PemilikUserGuid_LokasiId",
                table: "pemilik_lokasi",
                newName: "IX_pemilik_lokasi_PemilikKantinId_LokasiId");

            migrationBuilder.CreateTable(
                name: "pemilik_kantin",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    NamaPemilik = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    PasswordHash = table.Column<string>(type: "character varying(255)", maxLength: 255, nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    Username = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_pemilik_kantin", x => x.Id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_pemilik_kantin_Username",
                table: "pemilik_kantin",
                column: "Username",
                unique: true);

            migrationBuilder.AddForeignKey(
                name: "FK_pemilik_lokasi_pemilik_kantin_PemilikKantinId",
                table: "pemilik_lokasi",
                column: "PemilikKantinId",
                principalTable: "pemilik_kantin",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);
        }
    }
}
