using AbpZero.DbMigrations;
using AbpZero.EntityFrameworkCore;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Volo.Abp;
using Volo.Abp.AspNetCore.Mvc;
using Volo.Abp.AspNetCore.Mvc.AntiForgery;
using Volo.Abp.Modularity;
using Volo.Abp.Security.Claims;
using Volo.Abp.Shared.Hosting.AspNetCore;
using Volo.Abp.Shared.Hosting.Microservices;
using Volo.Abp.Threading;

namespace AbpZero;

[DependsOn(
    typeof(AbpSharedHostingMicroservicesModule),
    typeof(AbpZeroApplicationModule),
    typeof(AbpZeroEntityFrameworkCoreModule)
)]
public class AbpZeroHttpApiHostModule : AbpModule
{
    public override void ConfigureServices(ServiceConfigurationContext context)
    {
        var configuration = context.Services.GetConfiguration();

        Configure<AbpAspNetCoreMvcOptions>(options =>
        {
            options.ConventionalControllers.Create(typeof(AbpZeroApplicationModule).Assembly, opt =>
            {
                opt.RemoteServiceName = AbpZeroRemoteServiceConsts.RemoteServiceName;
                opt.RootPath = AbpZeroRemoteServiceConsts.RootPath;
            });
        });

        JwtBearerConfigurationHelper.Configure(context, "AbpZero");
        CorsConfigurationHelper.Configure(context);

#if DEBUG
        SwaggerConfigurationHelper.Configure(context, "AbpZero");
#endif

        Configure<AbpAntiForgeryOptions>(options => options.AutoValidate = false);
        context.Services.Configure<AbpClaimsPrincipalFactoryOptions>(options =>
        {
            options.IsDynamicClaimsEnabled = true;
            options.RemoteRefreshUrl = configuration["AuthServer:Authority"] + options.RemoteRefreshUrl;
        });
    }

    public override void OnApplicationInitialization(ApplicationInitializationContext context)
    {
        var app = context.GetApplicationBuilder();
        var env = context.GetEnvironment();

        if (env.IsDevelopment())
        {
            app.UseDeveloperExceptionPage();
        }
        else
        {
            app.UseHsts();
        }

        app.UseCorrelationId();
        app.UseStaticFiles();
        app.UseRouting();
        app.UseCors();
        app.UseDynamicClaims();
        app.UseAuthentication();
        app.UseAbpRequestLocalization();
        app.UseAuthorization();

#if DEBUG
        app.UseSwagger();
        app.UseAbpSwaggerUI(options => { options.SwaggerEndpoint("/swagger/v1/swagger.json", "Support APP API"); });
#endif
        app.UseUnitOfWork();
        app.UseAbpSerilogEnrichers();
        app.UseConfiguredEndpoints();
    }

    public override void OnPostApplicationInitialization(ApplicationInitializationContext context)
    {
        AsyncHelper.RunSync(async () =>
        {
            await context.ServiceProvider
                .GetRequiredService<AbpZeroDatabaseMigrationChecker>()
                .CheckAndApplyDatabaseMigrationsAsync();
        });
    }
}