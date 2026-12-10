using Bookstore.Data;
using System.Threading.Tasks;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.AspNetCore.Mvc;

namespace Bookstore.Web.Areas.Admin.Controllers
{
    public class DashboardController : AdminAreaControllerBase
    {
        private readonly BookstoreProcedures procedures;
        public DashboardController(BookstoreProcedures procedures)
        {
            this.procedures = procedures;
        }

        public async Task<ActionResult> Index()
        {
            return View(await procedures.GetAdminDashboardAsync());
        }
    }
}