using Microsoft.AspNetCore;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using System;
using System.Linq;
using System.Threading.Tasks;

namespace Kantin.Web
{
    public class Program
    {
        public static async Task<int> Main(string[] args)
        {
            try
            {
                var hostBuilder = CreateHostBuilder(args);
                var host = hostBuilder.Build();
                IConfiguration config;
                
                using (var scope = host.Services.CreateScope())
                {
                    var scopedServices = scope.ServiceProvider;
                    config = scopedServices.GetRequiredService<IConfiguration>();
                    try
                    {
                        await EnsureDataStorageIsReady(scopedServices);
                    }
                    catch (Exception ex)
                    {
                        var logger = scopedServices.GetRequiredService<ILogger<Program>>();
                        logger.LogError(ex, "An error occurred while migrating the database.");
                    }
                }

                var env = host.Services.GetRequiredService<IWebHostEnvironment>();
                var loggerFactory = host.Services.GetRequiredService<ILoggerFactory>();
                ConfigureLogging(env, loggerFactory, host.Services, config);

                await host.RunAsync();
                return 0;
            }
            catch (Exception ex)
            {
                Console.WriteLine("Host terminated unexpectedly.");
                Console.WriteLine(ex.ToString());
                return -1;
            }
        }

        public static IHostBuilder CreateHostBuilder(string[] args) =>
            Host.CreateDefaultBuilder(args)
                .ConfigureWebHostDefaults(webBuilder =>
                {
                    webBuilder.UseStartup<Startup>();
                });

        private static async Task EnsureDataStorageIsReady(IServiceProvider scopedServices)
        {
            var deletePostsOlderThanDays = 90;
            await LoggingEFStartup.InitializeDatabaseAsync(scopedServices, deletePostsOlderThanDays);
            await CoreEFStartup.InitializeDatabaseAsync(scopedServices);
            await SimpleContentEFStartup.InitializeDatabaseAsync(scopedServices);
            await DynamicPolicyEFCore.InitializeDatabaseAsync(scopedServices);

            var hostEnv = scopedServices.GetRequiredService<IWebHostEnvironment>();
            if (hostEnv.IsEnvironment("Staging"))
            {
                var kantinDb = scopedServices.GetRequiredService<Kantin.Data.KantinDbContext>();
                await Kantin.Data.InitialDataSeeder.SeedAsync(kantinDb);
            }
        }

        private static void ConfigureLogging(
            IWebHostEnvironment env,
            ILoggerFactory loggerFactory,
            IServiceProvider serviceProvider,
            IConfiguration config
            )
        {
            var dbLoggerConfig = config.GetSection("DbLoggerConfig").Get<cloudscribe.Logging.Models.DbLoggerConfig>();
            LogLevel minimumLevel;
            string levelConfig;
            if (env.IsProduction())
            {
                levelConfig = dbLoggerConfig.ProductionLogLevel;
            }
            else
            {
                levelConfig = dbLoggerConfig.DevLogLevel;
            }
            switch (levelConfig)
            {
                case "Debug":
                    minimumLevel = LogLevel.Debug;
                    break;

                case "Information":
                    minimumLevel = LogLevel.Information;
                    break;

                case "Trace":
                    minimumLevel = LogLevel.Trace;
                    break;

                default:
                    minimumLevel = LogLevel.Warning;
                    break;
            }
            
            // a customizable filter for logging
            // add exclusions in appsettings.json to remove noise in the logs
            bool logFilter(string loggerName, LogLevel logLevel)
            {
                if (dbLoggerConfig.ExcludedNamesSpaces.Any(f => loggerName.StartsWith(f)))
                {
                    return false;
                }

                if (logLevel < minimumLevel)
                {
                    return false;
                }

                if (dbLoggerConfig.BelowWarningExcludedNamesSpaces.Any(f => loggerName.StartsWith(f)) && logLevel < LogLevel.Warning)
                {
                    return false;
                }
                return true;
            }

            loggerFactory.AddDbLogger(serviceProvider, logFilter);
        }
    }
}
