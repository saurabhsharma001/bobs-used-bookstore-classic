using Bookstore.Data;
using System.Threading.Tasks;
using System.Web.Mvc;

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
