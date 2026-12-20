using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using Kantin.Web.Kantin.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kantin.Web.Kantin.Data
{
    /// <summary>
    /// Loads the initial data snapshot (exported from the local dev database)
    /// after migrations have run. Runs only when the kantin locations table is empty,
    /// so data edited later is never overwritten. Every INSERT is ON CONFLICT DO NOTHING.
    /// </summary>
    public static class InitialDataSeeder
    {
        private const string ResourceName = "Kantin.Web.Kantin.Data.Seed.initial-data.sql";

        public static async Task SeedAsync(KantinDbContext db)
        {
            if (await db.Lokasi.AnyAsync())
            {
                return;
            }

            var asm = Assembly.GetExecutingAssembly();
            using var stream = asm.GetManifestResourceStream(ResourceName)
                ?? throw new InvalidOperationException($"Embedded resource '{ResourceName}' not found.");
            using var reader = new StreamReader(stream);
            var script = await reader.ReadToEndAsync();

            await db.Database.ExecuteSqlRawAsync(script);
        }
    }
}
