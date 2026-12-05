using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Kantin.Web.Kantin.Data.Migrations
{
    /// <inheritdoc />
    public partial class KantinUtamaFlag : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "IsUtama",
                table: "lokasi",
                type: "boolean",
                nullable: false,
                defaultValue: false);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "IsUtama",
                table: "lokasi");
        }
    }
}
