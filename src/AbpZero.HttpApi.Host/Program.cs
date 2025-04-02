using System;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Hosting;
using Serilog;
using Volo.Abp.Shared.Hosting.AspNetCore;

namespace AbpZero;

public class Program
{
    public static int Main(string[] args)
    {
        var assemblyName = typeof(Program).Assembly.GetName().Name ?? "KnowledgeBaseService";
        SerilogConfigurationHelper.Configure(assemblyName);
        try
        {
            Log.Information("Starting web host");
            CreateHostBuilder(args).Build().Run();
            return 0;
        }
        catch (Exception ex)
        {
            Log.Fatal(ex, "Host terminated unexpectedly!");
            return 1;
        }
        finally
        {
            Log.CloseAndFlush();
        }
    }

    internal static IHostBuilder CreateHostBuilder(string[] args)
    {
        return Host.CreateDefaultBuilder(args)
            .AddAppSettingsSecretsJson()
            .ConfigureWebHostDefaults(webBuilder =>
            {
                webBuilder.UseStartup<Startup>().ConfigureAppConfiguration((_, builder) =>
                {
                    AppsettingsHelper.ConfigurePublicConfig(builder);
                    var configuration = builder.Build();
                    webBuilder = webBuilder.UseUrls(configuration["App:SelfUrl"]!);
                });
            })
            .UseAutofac()
            .UseSerilog();
    }
}