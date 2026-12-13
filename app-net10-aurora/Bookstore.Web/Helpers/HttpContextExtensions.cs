using System;
using System.Drawing;
using System.Net;
using Microsoft.AspNetCore.Http;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

namespace Bookstore.Web.Helpers
{
    public static class HttpContextExtensions
    {
        public static string GetShoppingCartCorrelationId(this HttpContext context)
        {
            var CookieKey = "ShoppingCartId";
            var cookieOptions = new CookieOptions
            {
                Expires = DateTime.Now.AddYears(1),
                Path = "/"
            };
            string shoppingCartClientId = context.Request.Cookies[CookieKey];
            //var shoppingCartClientId = context.Request.Cookies[CookieKey].Value;
            if (string.IsNullOrWhiteSpace(shoppingCartClientId))
            {
                shoppingCartClientId = context.User.Identity.IsAuthenticated ? context.User.GetSub() : Guid.NewGuid().ToString();
            }

            // The original wrote a session cookie (new HttpCookie(name, value), no Expires) with System.Web's default path "/";
            // cookieOptions above was never applied, so it is not applied here either.
            context.Response.Cookies.Append(CookieKey, shoppingCartClientId, new CookieOptions { Path = "/" });
            return shoppingCartClientId;
        }
    }
}