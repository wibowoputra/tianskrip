using System;
using Kantin.Web.Kantin.Data;
using Kantin.Web.Kantin.Payments;
using Kantin.Web.Kantin.Services;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace Kantin.Web.Kantin
{
    public static class KantinServiceCollectionExtensions
    {
        public static IServiceCollection AddKantin(this IServiceCollection services, IConfiguration config)
        {
            var connectionString = config.GetConnectionString("EntityFrameworkConnection");

            services.AddDbContext<KantinDbContext>(o => o.UseNpgsql(connectionString, n => n.MigrationsHistoryTable("__kantin_migrations")));

            services.Configure<KantinOptions>(config.GetSection("Kantin"));
            services.Configure<SumopodOptions>(o =>
            {
                config.GetSection("Sumopod").Bind(o);
                o.ApiKey = Environment.GetEnvironmentVariable("SUMOPOD_API_KEY") ?? o.ApiKey;
            });

            services.AddHttpClient<SumopodClient>((sp, client) =>
            {
                var options = sp.GetRequiredService<Microsoft.Extensions.Options.IOptions<SumopodOptions>>().Value;
                client.BaseAddress = new Uri(options.BaseUrl.TrimEnd('/') + "/");
            });

            services.AddSingleton<SumopodWebhookVerifier>();
            services.AddScoped<OrderService>();
            services.AddScoped<CloudscribeOwnerAuth>();
            services.AddScoped<SellerAuthService>();

            var jwtSecret = config["Kantin:JwtSecret"];
            if (string.IsNullOrEmpty(jwtSecret) || jwtSecret.Length < 32)
            {
                throw new InvalidOperationException("Kantin:JwtSecret wajib diisi minimal 32 karakter");
            }

            services.AddAuthentication().AddJwtBearer(SellerAuthService.Scheme, o =>
            {
                o.MapInboundClaims = false;
                o.TokenValidationParameters = new Microsoft.IdentityModel.Tokens.TokenValidationParameters
                {
                    ValidateIssuer = true,
                    ValidIssuer = SellerAuthService.Issuer,
                    ValidateAudience = true,
                    ValidAudience = SellerAuthService.Audience,
                    ValidateIssuerSigningKey = true,
                    IssuerSigningKey = SellerAuthService.SigningKey(config),
                    ValidateLifetime = true,
                    RoleClaimType = System.Security.Claims.ClaimTypes.Role,
                    NameClaimType = System.Security.Claims.ClaimTypes.NameIdentifier,
                };
            });

            return services;
        }
    }
}
