using System;
using System.Security.Claims;
using System.Threading.Tasks;
using Bookstore.Domain.Customers;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.AspNetCore.Http;

namespace Bookstore.Web.Helpers
{
    // Ported from Microsoft.Owin.OwinMiddleware; registered in Startup.Configure with
    // app.UseMiddleware<LocalAuthenticationMiddleware>() (local authentication mode only),
    // after UseAuthentication and before UseAuthorization.
    public class LocalAuthenticationMiddleware     {
RequestDelegate _next = null;        internal const string CookieName = "BookstoreNet10.LocalAuthentication";
        private const string UserId = "FB6135C7-1464-4A72-B74E-4B63D343DD09";
        // ICustomerService is resolved per request in InvokeAsync: middleware is created once, so a scoped
        // service taken in the constructor would fail when the host starts.
        public LocalAuthenticationMiddleware(RequestDelegate next)         {
_next = next;        }

        public async Task InvokeAsync(HttpContext context, ICustomerService customerService)
        {
            if (context.Request.Path.Value?.StartsWith("/Authentication/Login") == true)
            {
                CreateClaimsPrincipal(context);
                await SaveCustomerDetailsAsync(context, customerService);
                context.Response.Cookies.Append(CookieName, "1", new CookieOptions
                {
                    Expires = DateTimeOffset.UtcNow.AddDays(1),
                    HttpOnly = true,
                    Secure = context.Request.IsHttps,
                    SameSite = SameSiteMode.Lax
                });
                context.Response.Redirect("/");
            }
            else if (context.Request.Cookies[CookieName] == "1")
            {
                CreateClaimsPrincipal(context);
                await SaveCustomerDetailsAsync(context, customerService);
                await _next.Invoke(context);
            }
            else
            {
                await _next.Invoke(context);
            }
        }

        private void CreateClaimsPrincipal(HttpContext context)
        {
            var identity = new ClaimsIdentity("Application");
            identity.AddClaim(new Claim(ClaimTypes.Name, "bookstoreuser"));
            identity.AddClaim(new Claim(ClaimTypes.NameIdentifier, UserId));
            identity.AddClaim(new Claim("given_name", "Bookstore"));
            identity.AddClaim(new Claim("family_name", "User"));
            identity.AddClaim(new Claim(ClaimTypes.Role, "Administrators"));
            context.User = new ClaimsPrincipal(identity);
        }

        private async Task SaveCustomerDetailsAsync(HttpContext context, ICustomerService customerService)
        {
            var identity = (ClaimsIdentity)context.User.Identity;
            var dto = new CreateOrUpdateCustomerDto(identity.GetSub(), identity.Name, identity.FindFirst("given_name")?.Value, identity.FindFirst("family_name")?.Value);
            await customerService.CreateOrUpdateCustomerAsync(dto);
        }
    }
}