using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Configuration;
using Npgsql;

namespace Kantin.Web.Kantin.Services
{
    public class CloudscribeOwnerAuth
    {
        public const string RoleName = "pemilik_kantin";

        private static readonly PasswordHasher<object> Hasher = new();

        private readonly string _connectionString;

        public CloudscribeOwnerAuth(IConfiguration config)
        {
            _connectionString = config.GetConnectionString("EntityFrameworkConnection")
                ?? throw new InvalidOperationException("ConnectionStrings:EntityFrameworkConnection belum dikonfigurasi");
        }

        public async Task<IReadOnlyList<OwnerSite>> ListSitesAsync(CancellationToken ct)
        {
            await using var conn = new NpgsqlConnection(_connectionString);
            await conn.OpenAsync(ct);

            await using var cmd = new NpgsqlCommand(
                """
                SELECT site_folder_name, site_name
                FROM cs_site
                WHERE site_folder_name IS NOT NULL AND is_server_admin_site = false
                ORDER BY site_name
                """, conn);

            var sites = new List<OwnerSite>();
            await using var reader = await cmd.ExecuteReaderAsync(ct);
            while (await reader.ReadAsync(ct))
            {
                sites.Add(new OwnerSite(reader.GetString(0), reader.GetString(1)));
            }
            return sites;
        }

        public async Task<OwnerIdentity?> VerifyAsync(string siteFolder, string username, string password, CancellationToken ct)
        {
            await using var conn = new NpgsqlConnection(_connectionString);
            await conn.OpenAsync(ct);

            var siteId = await FindSiteIdAsync(conn, siteFolder, ct);
            if (siteId is null)
            {
                return null;
            }

            var user = await FindUserAsync(conn, siteId.Value, username, ct);
            if (user is null || user.IsLockedOut || !user.AccountApproved)
            {
                return null;
            }

            if (Hasher.VerifyHashedPassword(new object(), user.PasswordHash, password) == PasswordVerificationResult.Failed)
            {
                return null;
            }

            if (!await IsInRoleAsync(conn, siteId.Value, user.UserId, RoleName, ct))
            {
                return null;
            }

            return new OwnerIdentity(user.UserId, user.UserName);
        }

        private static async Task<Guid?> FindSiteIdAsync(NpgsqlConnection conn, string siteFolder, CancellationToken ct)
        {
            await using var cmd = new NpgsqlCommand(
                """
                SELECT id FROM cs_site
                WHERE lower(site_folder_name) = lower(@folder) AND is_server_admin_site = false
                LIMIT 1
                """, conn);
            cmd.Parameters.AddWithValue("folder", siteFolder);
            var result = await cmd.ExecuteScalarAsync(ct);
            return result is null or DBNull ? null : (Guid)result;
        }

        private static async Task<CloudscribeUser?> FindUserAsync(NpgsqlConnection conn, Guid siteId, string userName, CancellationToken ct)
        {
            await using var cmd = new NpgsqlCommand(
                """
                SELECT id, user_name, password_hash, is_locked_out, account_approved
                FROM cs_user
                WHERE site_id = @siteid AND normalized_user_name = upper(@username)
                LIMIT 1
                """, conn);
            cmd.Parameters.AddWithValue("siteid", siteId);
            cmd.Parameters.AddWithValue("username", userName);

            await using var reader = await cmd.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct))
            {
                return null;
            }

            return new CloudscribeUser(
                reader.GetGuid(0),
                reader.GetString(1),
                reader.GetString(2),
                reader.GetBoolean(3),
                reader.GetBoolean(4));
        }

        private static async Task<bool> IsInRoleAsync(NpgsqlConnection conn, Guid siteId, Guid userId, string roleName, CancellationToken ct)
        {
            await using var cmd = new NpgsqlCommand(
                """
                SELECT 1
                FROM cs_user_role ur
                JOIN cs_role r ON r.id = ur.role_id
                WHERE r.site_id = @siteid AND ur.user_id = @userid AND r.normalized_role_name = upper(@role)
                LIMIT 1
                """, conn);
            cmd.Parameters.AddWithValue("siteid", siteId);
            cmd.Parameters.AddWithValue("userid", userId);
            cmd.Parameters.AddWithValue("role", roleName);
            return await cmd.ExecuteScalarAsync(ct) is not null;
        }

        private sealed record CloudscribeUser(
            Guid UserId,
            string UserName,
            string PasswordHash,
            bool IsLockedOut,
            bool AccountApproved);
    }

    public record OwnerSite(string Folder, string Name);

    public record OwnerIdentity(Guid UserId, string UserName);
}
