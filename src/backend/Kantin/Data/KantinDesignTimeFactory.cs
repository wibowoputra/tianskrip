using System;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace Kantin.Web.Kantin.Data
{
    public class KantinDesignTimeFactory : IDesignTimeDbContextFactory<KantinDbContext>
    {
        public KantinDbContext CreateDbContext(string[] args)
        {
            var connectionString = Environment.GetEnvironmentVariable("KANTIN_CONNECTION")
                ?? "Host=localhost;Port=5432;Database=kantin;Username=kantin;Password=kantin_dev_pw";

            var options = new DbContextOptionsBuilder<KantinDbContext>()
                .UseNpgsql(connectionString, o => o.MigrationsHistoryTable("__kantin_migrations"))
                .Options;

            return new KantinDbContext(options);
        }
    }
}
