using System;
using System.Threading.Tasks;
using Bookstore.Data;
using Bookstore.Web.Helpers;
using Bookstore.Domain.Offers;
using Bookstore.Domain.ReferenceData;
using Bookstore.Web.Areas.Admin.Models.Offers;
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
    public class OffersController : AdminAreaControllerBase
    {
        private readonly IOfferService offerService;
        private readonly IReferenceDataService referenceDataService;
        public OffersController(IOfferService offerService, IReferenceDataService referenceDataService)
        {
            this.offerService = offerService;
            this.referenceDataService = referenceDataService;
        }

        public async Task<ActionResult> Index(OfferFilters filters, int pageIndex = 1, int pageSize = 10)
        {
            var offers = await offerService.GetOffersAsync(filters, pageIndex, pageSize);
            var referenceData = await referenceDataService.GetAllReferenceDataAsync();
            return View(new OfferIndexViewModel(offers, referenceData));
        }

        // ASP.NET Core strips the "Async" suffix from action names by default; [ActionName] keeps the MVC 5 URLs
        // (/Admin/Offers/ApproveAsync etc.) that the views post to.
        [HttpPost, ValidateAntiForgeryToken, ActionName("ApproveAsync")]
        public async Task<ActionResult> ApproveAsync(int id, string rowVersion)
        {
            return await UpdateOfferStatus(id, rowVersion, OfferStatus.Approved, "The offer has been approved");
        }

        [HttpPost, ValidateAntiForgeryToken, ActionName("RejectAsync")]
        public async Task<ActionResult> RejectAsync(int id, string rowVersion)
        {
            return await UpdateOfferStatus(id, rowVersion, OfferStatus.Rejected, "The offer has been rejected");
        }

        [HttpPost, ValidateAntiForgeryToken, ActionName("ReceivedAsync")]
        public async Task<ActionResult> ReceivedAsync(int id, string rowVersion)
        {
            return await UpdateOfferStatus(id, rowVersion, OfferStatus.Received, "The book has been received");
        }

        [HttpPost, ValidateAntiForgeryToken, ActionName("PaidAsync")]
        public async Task<ActionResult> PaidAsync(int id, string rowVersion)
        {
            return await UpdateOfferStatus(id, rowVersion, OfferStatus.Paid, "The customer has been paid");
        }

        private async Task<ActionResult> UpdateOfferStatus(int id, string rowVersion, OfferStatus status, string message)
        {
            if (string.IsNullOrEmpty(rowVersion) || rowVersion.Length != 12)
                return BadRequest();
            byte[] expectedVersion;
            try
            {
                expectedVersion = Convert.FromBase64String(rowVersion);
            }
            catch (FormatException)
            {
                return BadRequest();
            }

            if (expectedVersion.Length != 8)
                return BadRequest();
            try
            {
                await offerService.UpdateOfferStatusAsync(new UpdateOfferStatusDto(id, status, expectedVersion, User.GetSub()));
                TempData["Message"] = message;
            }
            catch (BookstoreWorkflowException error)
            {
                TempData["Message"] = error.Message;
            }

            return RedirectToAction("Index");
        }
    }
}