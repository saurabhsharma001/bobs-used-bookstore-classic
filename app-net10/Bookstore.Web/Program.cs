using System.ComponentModel;
using System.Globalization;
using System.Reflection;
using System.Security.Claims;
using Amazon.Rekognition;
using Amazon.S3;
using Autofac;
using Autofac.Extensions.DependencyInjection;
using BobsBookstoreClassic.Data;
using Bookstore.Common;
using Bookstore.Data;
using Bookstore.Data.FileServices;
using Bookstore.Data.ImageResizeService;
using Bookstore.Data.ImageValidationServices;
using Bookstore.Data.Repositories;
using Bookstore.Domain;
using Bookstore.Domain.Addresses;
using Bookstore.Domain.Books;
using Bookstore.Domain.Carts;
using Bookstore.Domain.Customers;
using Bookstore.Domain.Offers;
using Bookstore.Domain.Orders;
using Bookstore.Domain.ReferenceData;
using Bookstore.Web.Filters;
using Bookstore.Web.Helpers;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authentication.OpenIdConnect;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Authorization;
using Microsoft.AspNetCore.Mvc.Controllers;
using Microsoft.AspNetCore.Mvc.Core.Infrastructure;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.IdentityModel.Protocols.OpenIdConnect;
using Microsoft.IdentityModel.Tokens;
using NLog.AWS.Logger;
using NLog.Config;
using NLog.Targets;
using NLog.Web;

// Program.cs replaces Global.asax (MvcApplication.Application_Start / Application_Error), the OWIN
// Startup (Startup.cs.bak, [assembly: OwinStartup]) and the ASP.NET Core Startup.cs class.
var builder = WebApplication.CreateBuilder(args);

// ---------------------------------------------------------------------------------------------
// Configuration (Web.config appSettings / connectionStrings -> appsettings.json "AppSettings" /
// "ConnectionStrings"). Bookstore.Data reads them through BookstoreConfiguration, so it is fed
// first: the Services/* flags decide everything below.
// ---------------------------------------------------------------------------------------------
BookstoreConfiguration.Configure(builder.Configuration);

// ConfigurationSetup.ConfigureConfiguration: AWS Systems Manager Parameter Store values, now loaded
// through the Systems Manager configuration provider instead of synchronous GetParameter calls.
// Each path is loaded under its own "SystemsManager:<Area>" prefix, then copied into
// BookstoreConfiguration with the key names the original produced.
var rootPath = "/" + Constants.AppName;
const string parameterStoreSection = "SystemsManager";

void AddParameterStorePath(string path, string area) =>
    builder.Configuration.AddSystemsManager(source =>
    {
        source.Path = rootPath + path;
        source.Prefix = $"{parameterStoreSection}:{area}";
        source.AwsOptions = builder.Configuration.GetAWSOptions();
        source.Optional = false; // the original failed the start when Parameter Store could not be read
    });

if (BookstoreConfiguration.GetSetting("Services/Database") == "aws")
{
    AddParameterStorePath("/Database", "Database");
}

if (BookstoreConfiguration.GetSetting("Services/Authentication") == "aws")
{
    AddParameterStorePath("/Authentication", "Authentication");
}

if (BookstoreConfiguration.GetSetting("Services/FileService") == "aws")
{
    AddParameterStorePath("/Files", "Files");
}

foreach (var (key, value) in builder.Configuration.GetSection(parameterStoreSection).AsEnumerable(makePathsRelative: true))
{
    if (value == null)
    {
        continue;
    }

    // The provider turns "/BobsUsedBooksClassic/Files/BucketName" into "Files:BucketName"; the
    // original's setting keys use '/' ("Files/BucketName", "Authentication/Cognito/LocalClientId").
    var name = key.Replace(':', '/');

    const string databasePrefix = "Database/";
    if (name.StartsWith(databasePrefix, StringComparison.Ordinal))
    {
        // "/BobsUsedBooksClassic/Database/ConnectionStrings/BookstoreDatabaseConnection"
        // -> setting "ConnectionStrings/BookstoreDatabaseConnection", and the connection string the DI setup reads.
        var settingKey = name.Substring(databasePrefix.Length);
        BookstoreConfiguration.AddSetting(settingKey, value);

        const string connectionStringsPrefix = "ConnectionStrings/";
        if (settingKey.StartsWith(connectionStringsPrefix, StringComparison.Ordinal))
        {
            BookstoreConfiguration.AddConnectionString(settingKey.Substring(connectionStringsPrefix.Length), value);
        }
    }
    else
    {
        // "Authentication/Cognito/..." and "Files/..." (parameter name minus the root path).
        BookstoreConfiguration.AddSetting(name, value);
    }
}

// ---------------------------------------------------------------------------------------------
// Logging (LoggingSetup.ConfigureLogging) on NLog.Web.AspNetCore.
// ---------------------------------------------------------------------------------------------
var loggingConfiguration = new LoggingConfiguration();
Target loggingTarget = BookstoreConfiguration.GetSetting("Services/LoggingService") == "aws"
    ? new AWSTarget { LogGroup = Constants.AppName }
    : new DebuggerTarget();
loggingConfiguration.AddTarget("aws", loggingTarget);
loggingConfiguration.LoggingRules.Add(new LoggingRule("*", NLog.LogLevel.Info, loggingTarget));
NLog.LogManager.Configuration = loggingConfiguration;

builder.Host.UseNLog();

// ---------------------------------------------------------------------------------------------
// MVC (FilterConfig.RegisterGlobalFilters, plus the MVC 5 answers the app's pages rely on).
// ---------------------------------------------------------------------------------------------
builder.Services.AddControllersWithViews(options =>
{
    // filters.Add(new AuthorizeAttribute()): every action requires sign-in unless it is [AllowAnonymous].
    options.Filters.Add(new AuthorizeFilter());

    // filters.Add(new HandleErrorAttribute()) is replaced by app.UseExceptionHandler("/Home/Error") below.

    // MVC 5 threw HttpAntiForgeryException on a failed check (error page, 500); ASP.NET Core answers an empty 400.
    options.Filters.Add(new AntiforgeryFailureThrows());
    // MVC 5 threw before the action when a non-nullable value parameter got no value.
    options.Filters.Add(new Mvc5MissingValueFilter());
    // MVC 5 wrote a returned non-ActionResult value as text/html, and null as an empty 200.
    options.Filters.Add(new Mvc5PlainValueFilter());
});

// [PORT-NOTE] dropped AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier:
// ASP.NET Core derives the anti-forgery user id from the principal (it uses the NameIdentifier claim
// both authentication modes issue).
// [PORT-NOTE] dropped BundleConfig.RegisterBundles: System.Web.Optimization does not exist on ASP.NET Core;
// the views link the files under wwwroot/Content and wwwroot/Scripts directly.
// [PORT-NOTE] dropped AreaRegistration.RegisterAllAreas and routes.IgnoreRoute("{resource}.axd/{*pathInfo}"):
// the Admin area is mapped by AdminAreaRegistration.RegisterArea(app) below; .axd handlers do not exist on ASP.NET Core.

// ---------------------------------------------------------------------------------------------
// Database (ApplicationDbContext is EF Core with a DbContextOptions<ApplicationDbContext> constructor).
// ---------------------------------------------------------------------------------------------
var connectionString = BookstoreConfiguration.GetConnectionString("BookstoreDatabaseConnection");
// No navigation of the model is virtual and the context disables lazy loading, so no lazy-loading proxies.
builder.Services.AddDbContext<ApplicationDbContext>(o => o.UseSqlServer(connectionString));

// ---------------------------------------------------------------------------------------------
// Dependency injection (DependencyInjectionSetup.ConfigureDependencyInjection) on Autofac, through
// the host's service provider factory so the container also holds the host's services.
// [PORT-NOTE] dropped RegisterControllers, DependencyResolver.SetResolver and UseAutofacMiddleware:
// controllers are created by ASP.NET Core and resolve their dependencies from this container.
// [PORT-NOTE] dropped RegisterType<LocalAuthenticationMiddleware>(): it is now convention-based middleware
// (RequestDelegate constructor) activated by app.UseMiddleware<LocalAuthenticationMiddleware>() below.
// ---------------------------------------------------------------------------------------------
builder.Host.UseServiceProviderFactory(new AutofacServiceProviderFactory());
builder.Host.ConfigureContainer<ContainerBuilder>(container =>
{
    container.RegisterType<BookService>().As<IBookService>();
    container.RegisterType<OrderService>().As<IOrderService>();
    container.RegisterType<ReferenceDataService>().As<IReferenceDataService>();
    container.RegisterType<OfferService>().As<IOfferService>();
    container.RegisterType<CustomerService>().As<ICustomerService>();
    container.RegisterType<AddressService>().As<IAddressService>();
    container.RegisterType<ShoppingCartService>().As<IShoppingCartService>();
    container.RegisterType<ImageResizeService>().As<IImageResizeService>();
    // ApplicationDbContext (was InstancePerRequest) is registered as scoped by AddDbContext above.
    container.RegisterType<BookstoreProcedures>();
    container.RegisterType<CustomerRepository>().As<ICustomerRepository>();
    container.RegisterType<AddressRepository>().As<IAddressRepository>();
    container.RegisterType<BookRepository>().As<IBookRepository>();
    container.RegisterType<OfferRepository>().As<IOfferRepository>();
    container.RegisterType<ShoppingCartRepository>().As<IShoppingCartRepository>();
    container.RegisterType<OrderRepository>().As<IOrderRepository>();
    container.RegisterType<ReferenceDataRepository>().As<IReferenceDataRepository>();
    container.RegisterGeneric(typeof(PaginatedList<>)).As(typeof(IPaginatedList<>)).InstancePerLifetimeScope();

    if (BookstoreConfiguration.GetSetting("Services/FileService") == "aws")
    {
        container.RegisterType<AmazonS3Client>().As<IAmazonS3>();
        container.RegisterType<S3FileService>().As<IFileService>();
    }
    else
    {
        // Was Path.Combine(HttpRuntime.AppDomainAppPath, "Content"): the Content folder now lives under wwwroot.
        var webRootPath = builder.Environment.WebRootPath ?? Path.Combine(builder.Environment.ContentRootPath, "wwwroot");
        container.RegisterInstance(new LocalFileService(Path.Combine(webRootPath, "Content"))).As<IFileService>();
    }

    if (BookstoreConfiguration.GetSetting("Services/ImageValidationService") == "aws")
    {
        container.RegisterType<AmazonRekognitionClient>().As<IAmazonRekognition>();
        container.RegisterType<RekognitionImageValidationService>().As<IImageValidationService>();
    }
    else
    {
        container.RegisterType<LocalImageValidationService>().As<IImageValidationService>();
    }
});

// ---------------------------------------------------------------------------------------------
// Authentication (AuthenticationConfig.ConfigureAuthentication).
// ---------------------------------------------------------------------------------------------
var useCognito = BookstoreConfiguration.GetSetting("Services/Authentication") == "aws";

if (useCognito)
{
    builder.Services.AddAuthentication(o =>
        {
            // SetDefaultSignInAsAuthenticationType(CookieAuthenticationDefaults.AuthenticationType)
            o.DefaultScheme = CookieAuthenticationDefaults.AuthenticationScheme;
            o.DefaultSignInScheme = CookieAuthenticationDefaults.AuthenticationScheme;
            // OWIN's OpenIdConnect middleware was active, so 401s were turned into a Cognito sign-in.
            o.DefaultChallengeScheme = OpenIdConnectDefaults.AuthenticationScheme;
        })
        .AddCookie(CookieAuthenticationDefaults.AuthenticationScheme, o =>
        {
            // Keep the OWIN cookie name: AuthenticationController.CognitoSignOut deletes ".AspNet.Cookies".
            o.Cookie.Name = ".AspNet.Cookies";
            // The original had no login path; anonymous users are challenged by OpenID Connect (DefaultChallengeScheme).
            // A signed-in user lacking the role (Admin area) got a 401 and was sent to Cognito again in OWIN;
            // ASP.NET Core forbids instead, so send them to the login action, which redirects home.
            o.AccessDeniedPath = "/Authentication/Login";
        })
        .AddOpenIdConnect(OpenIdConnectDefaults.AuthenticationScheme, o =>
        {
            o.ClientId = BookstoreConfiguration.GetSetting("Authentication/Cognito/LocalClientId");
            o.MetadataAddress = BookstoreConfiguration.GetSetting("Authentication/Cognito/MetadataAddress");
            o.ResponseType = OpenIdConnectResponseType.Code; // RedeemCode = true: the code is redeemed by the handler
            o.Scope.Clear();
            o.Scope.Add("openid");
            o.Scope.Add("profile");
            o.SignInScheme = CookieAuthenticationDefaults.AuthenticationScheme;
            o.UseTokenLifetime = false;
            o.SaveTokens = true;
            // OWIN (JwtSecurityTokenHandler) mapped inbound claim types, so "sub" became ".../nameidentifier"
            // (read by ClaimsPrincipalExtensions.GetSub) and given_name/family_name became ".../givenname" and
            // ".../surname". Keep the mapping on so those lookups still match; "cognito:*" claims are not remapped.
            o.MapInboundClaims = true;
            o.TokenValidationParameters = new TokenValidationParameters
            {
                NameClaimType = "cognito:username",
                RoleClaimType = "cognito:groups"
            };
            o.Events = new OpenIdConnectEvents
            {
                OnRedirectToIdentityProvider = x =>
                {
                    x.ProtocolMessage.RedirectUri = x.Request.GetReturnUrl();

                    return Task.CompletedTask;
                },
                OnAuthorizationCodeReceived = x =>
                {
                    if (x.TokenEndpointRequest != null)
                    {
                        x.TokenEndpointRequest.RedirectUri = x.Request.GetReturnUrl();
                    }

                    return Task.CompletedTask;
                },
                OnTokenValidated = async x =>
                {
                    var service = x.HttpContext.RequestServices.GetRequiredService<ICustomerService>();

                    var identity = (ClaimsIdentity)x.Principal!.Identity!;

                    // As in the original, a token without given_name or family_name fails the sign-in
                    // (FindFirst returns null) instead of saving a customer with no first or last name.
                    var dto = new CreateOrUpdateCustomerDto(
                        identity.GetSub(),
                        identity.Name,
                        identity.FindFirst(y => y.Type.Contains("givenname"))!.Value,
                        identity.FindFirst(y => y.Type.Contains("surname"))!.Value);

                    await service.CreateOrUpdateCustomerAsync(dto);
                }
            };
        });
}
else
{
    // The OWIN local mode had no authentication middleware besides LocalAuthenticationMiddleware, and
    // Web.config set no forms authentication, so MVC 5's AuthorizeAttribute answered an anonymous or
    // non-admin request with a bare 401 (HttpUnauthorizedResult). ASP.NET Core needs a challenge/forbid
    // scheme for [Authorize], so a cookie scheme is registered whose challenge and forbid answer the same
    // bare 401 instead of redirecting. Users sign in through /Authentication/Login, which
    // LocalAuthenticationMiddleware answers by signing in the local user.
    builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme)
        .AddCookie(o =>
        {
            o.Events.OnRedirectToLogin = x =>
            {
                x.Response.StatusCode = StatusCodes.Status401Unauthorized;
                return Task.CompletedTask;
            };
            o.Events.OnRedirectToAccessDenied = x =>
            {
                // MVC 5's AuthorizeAttribute answered 401 for a missing role too.
                x.Response.StatusCode = StatusCodes.Status401Unauthorized;
                return Task.CompletedTask;
            };
        });
}

builder.Services.AddAuthorization();

// ---------------------------------------------------------------------------------------------
// Request culture: Web.config set no <globalization>, so IIS served every request in the server's culture.
// ---------------------------------------------------------------------------------------------
// PORT-TODO
// {"was": "mvc.localization.request_culture", "note": "The original server's culture is not in the repository; en-US is assumed (set Globalization:Culture to change it). Without it, a Linux container with no LANG renders prices and dates in the invariant culture."}
var culture = builder.Configuration["Globalization:Culture"] ?? "en-US";

var app = builder.Build();

// ---------------------------------------------------------------------------------------------
// Database creation and seeding (EF6 BookstoreDbInitializer set on the context in OnModelCreating).
// The original ran the initializer on the context's first use in every environment, so a missing
// database was created, seeded and given its stored procedures wherever the app ran. InitializeDatabase
// only creates and seeds when the database does not exist (EnsureCreated); an existing database is left as is.
// EF6's drop-and-recreate on a model change is not reproduced: EF Core has no model-hash check.
// ---------------------------------------------------------------------------------------------
if (builder.Configuration.GetValue("Database:InitializeOnStartup", true))
{
    using var scope = app.Services.CreateScope();
    var context = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
    new BookstoreDbInitializer().InitializeDatabase(context);
}

// ---------------------------------------------------------------------------------------------
// Pipeline.
// ---------------------------------------------------------------------------------------------
if (!app.Environment.IsDevelopment())
{
    // Application_Error logged Server.GetLastError() through NLog, and the global HandleErrorAttribute
    // rendered the shared Error view. ExceptionHandlerMiddleware logs the unhandled exception through
    // ILogger (routed to NLog by UseNLog above) and re-executes /Home/Error with status 500.
    // In Development the developer exception page (added by WebApplication) logs and shows it instead.
    app.UseExceptionHandler("/Home/Error");
}

// The original pipeline (Global.asax, OWIN Startup, Web.config) had no HTTPS redirection or HSTS:
// plain-HTTP requests are served directly, as before (the container listens on HTTP behind a TLS-terminating proxy).
app.UseStaticFiles();

app.UseRequestLocalization(new RequestLocalizationOptions()
    .SetDefaultCulture(culture)
    .AddSupportedCultures(culture)
    .AddSupportedUICultures(culture));

app.UseRouting();

app.UseAuthentication();

if (!useCognito)
{
    // Was app.UseMiddlewareFromContainer<LocalAuthenticationMiddleware>() in the OWIN pipeline.
    // It must run before UseAuthorization because it sets HttpContext.User for the local user.
    app.UseMiddleware<LocalAuthenticationMiddleware>();
}

app.UseAuthorization();

// AdminAreaRegistration: the Admin area route comes before the default route.
Bookstore.Web.Areas.AdminAreaRegistration.RegisterArea(app);

// RouteConfig.RegisterRoutes: "{controller}/{action}/{id}" with Home/Index defaults and an optional id.
// The namespaces restriction (Bookstore.Web.Controllers) is covered by [Area("Admin")] on the Admin controllers.
app.MapControllerRoute(
    name: "Default",
    pattern: "{controller=Home}/{action=Index}/{id?}");

app.Run();

namespace Bookstore.Web.Filters
{
    // MVC 5 threw on a failed anti-forgery check, so the error page answered 500; ASP.NET Core answers an empty 400.
    public sealed class AntiforgeryFailureThrows : IAlwaysRunResultFilter
    {
        public void OnResultExecuting(ResultExecutingContext context)
        {
            if (context.Result is IAntiforgeryValidationFailedResult)
            {
                throw new AntiforgeryValidationException("The anti-forgery token could not be validated.");
            }
        }

        public void OnResultExecuted(ResultExecutedContext context)
        {
        }
    }

    // MVC 5 threw before the action when a non-nullable value parameter got no value.
    public sealed class Mvc5MissingValueFilter : IActionFilter
    {
        public void OnActionExecuting(ActionExecutingContext context)
        {
            if (context.Controller is not Controller || context.ActionDescriptor is not ControllerActionDescriptor a)
            {
                return;
            }

            foreach (var p in a.MethodInfo.GetParameters())
            {
                if (p.ParameterType.IsValueType && Nullable.GetUnderlyingType(p.ParameterType) == null && !p.HasDefaultValue
                    && p.GetCustomAttribute<DefaultValueAttribute>() == null && !context.ActionArguments.ContainsKey(p.Name!))
                {
                    throw new ArgumentException($"The parameters dictionary contains a null entry for parameter '{p.Name}' of non-nullable type '{p.ParameterType}' for method '{a.MethodInfo}' in '{a.ControllerTypeInfo.FullName}'. An optional parameter must be a reference type, a nullable type, or be declared as an optional parameter.", "parameters");
                }
            }
        }

        public void OnActionExecuted(ActionExecutedContext context)
        {
        }
    }

    // MVC 5 wrote a returned value that is not an ActionResult as text/html, and null as an empty 200.
    public sealed class Mvc5PlainValueFilter : IResultFilter
    {
        public void OnResultExecuting(ResultExecutingContext context)
        {
            if (context.Controller is Controller && context.Result is ObjectResult { StatusCode: null } r && r.GetType() == typeof(ObjectResult))
            {
                context.Result = r.Value is { } v
                    ? new ContentResult { Content = Convert.ToString(v, CultureInfo.InvariantCulture), ContentType = "text/html" }
                    : new EmptyResult();
            }
        }

        public void OnResultExecuted(ResultExecutedContext context)
        {
        }
    }
}
