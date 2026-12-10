using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Routing;

namespace Bookstore.Web.Areas
{
    // ASP.NET Core has no AreaRegistration base class: areas are discovered through [Area("Admin")]
    // on the controllers, and the area route is mapped on the endpoint route builder.
    public static class AdminAreaRegistration
    {
        public static string AreaName
        {
            get
            {
                return "Admin";
            }
        }

        public static void RegisterArea(IEndpointRouteBuilder endpoints)
        {
            // MVC 5: "Admin/{controller}/{action}/{id}" with action = "Index", id optional; the namespaces
            // restriction is replaced by the [Area("Admin")] attribute on the Admin controllers.
            endpoints.MapAreaControllerRoute(
                name: "Admin_default",
                areaName: AreaName,
                pattern: "Admin/{controller}/{action=Index}/{id?}");
        }
    }
}