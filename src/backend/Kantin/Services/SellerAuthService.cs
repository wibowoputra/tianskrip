using System;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Threading;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Data;
using Kantin.Web.Kantin.Domain;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.IdentityModel.Tokens;

namespace Kantin.Web.Kantin.Services
{
    public class SellerAuthService
    {
        public const string Issuer = "kantin";
        public const string Audience = "kantin-seller";
        public const string Scheme = "SellerBearer";

        private static readonly PasswordHasher<Penjual> Hasher = new();

        private readonly KantinDbContext _db;
        private readonly SymmetricSecurityKey _key;

        public SellerAuthService(KantinDbContext db, IConfiguration config)
        {
            _db = db;
            _key = SigningKey(config);
        }

        public static SymmetricSecurityKey SigningKey(IConfiguration config)
        {
            var secret = config["Kantin:JwtSecret"]
                ?? throw new InvalidOperationException("Kantin:JwtSecret belum dikonfigurasi");
            return new SymmetricSecurityKey(System.Text.Encoding.UTF8.GetBytes(secret));
        }

        public static string HashPassword(string password) => Hasher.HashPassword(new Penjual(), password);

        public async Task<string> LoginAsync(string username, string password, CancellationToken ct)
        {
            var penjual = await _db.Penjual.AsNoTracking()
                .FirstOrDefaultAsync(p => p.Username == username, ct)
                ?? throw new KantinException(401, "Username atau password salah");

            if (Hasher.VerifyHashedPassword(penjual, penjual.PasswordHash, password) == PasswordVerificationResult.Failed)
            {
                throw new KantinException(401, "Username atau password salah");
            }

            var token = new JwtSecurityToken(
                issuer: Issuer,
                audience: Audience,
                claims: new[]
                {
                    new Claim(ClaimTypes.NameIdentifier, penjual.Id.ToString()),
                    new Claim("tenant_id", penjual.TenantId.ToString()),
                    new Claim(ClaimTypes.Role, "penjual"),
                },
                expires: DateTime.UtcNow.AddHours(8),
                signingCredentials: new SigningCredentials(_key, SecurityAlgorithms.HmacSha256));

            return new JwtSecurityTokenHandler().WriteToken(token);
        }
    }
}
