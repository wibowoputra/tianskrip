using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Kantin.Web.Kantin.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddPemilikKantin : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "pemilik_kantin",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    Username = table.Column<string>(type: "character varying(50)", maxLength: 50, nullable: false),
                    PasswordHash = table.Column<string>(type: "character varying(255)", maxLength: 255, nullable: false),
                    LokasiId = table.Column<Guid>(type: "uuid", nullable: false),
                    CreatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_pemilik_kantin", x => x.Id);
                    table.ForeignKey(
                        name: "FK_pemilik_kantin_lokasi_LokasiId",
                        column: x => x.LokasiId,
                        principalTable: "lokasi",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "IX_pemilik_kantin_LokasiId",
                table: "pemilik_kantin",
                column: "LokasiId");

            migrationBuilder.CreateIndex(
                name: "IX_pemilik_kantin_Username",
                table: "pemilik_kantin",
                column: "Username",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "pemilik_kantin");
        }
    }
}
