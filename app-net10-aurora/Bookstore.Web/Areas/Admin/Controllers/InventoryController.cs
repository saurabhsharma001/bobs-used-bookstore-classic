using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Bookstore.Data;
using Bookstore.Web.Areas.Admin.Models.Inventory;
using Bookstore.Domain.Books;
using Bookstore.Domain.ReferenceData;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.AspNetCore.Mvc;

using Microsoft.AspNetCore.Mvc.ModelBinding;

namespace Bookstore.Web.Areas.Admin.Controllers
{
    public class InventoryController : AdminAreaControllerBase
    {
        private readonly IBookService bookService;
        private readonly IReferenceDataService referenceDataService;
        private readonly BookstoreProcedures procedures;
        public InventoryController(IBookService bookService, IReferenceDataService referenceDataService, BookstoreProcedures procedures)
        {
            this.bookService = bookService;
            this.referenceDataService = referenceDataService;
            this.procedures = procedures;
        }

        public async Task<ActionResult> Index(BookFilters filters, int pageIndex = 1, int pageSize = 10)
        {
            var books = await bookService.GetBooksAsync(filters, pageIndex, pageSize);
            var referenceDataItems = await referenceDataService.GetAllReferenceDataAsync();
            return View(new InventoryIndexViewModel(books, referenceDataItems));
        }

        public ActionResult AdjustStock()
        {
            // ASP.NET Core TempData stores only simple values, so the stock changes travel as JSON.
            var stockChanges = TempData["StockChanges"] as string;
            return View((stockChanges == null ? null : System.Text.Json.JsonSerializer.Deserialize<List<StockChange>>(stockChanges)) ?? new List<StockChange>());
        }

        [HttpPost, ValidateAntiForgeryToken]
        public async Task<ActionResult> AdjustStock(string adjustments)
        {
            var rows = new Dictionary<int, int>();
            var lines = (adjustments ?? string.Empty).Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
            foreach (var line in lines)
            {
                if (string.IsNullOrWhiteSpace(line))
                    continue;
                var fields = line.Split(',');
                if (fields.Length != 2 || !int.TryParse(fields[0], out var bookId) || bookId <= 0 || !int.TryParse(fields[1], out var delta) || delta == 0 || rows.ContainsKey(bookId))
                {
                    ModelState.AddModelError("adjustments", "Enter one unique book ID and a nonzero quantity change on each line.");
                    break;
                }

                rows.Add(bookId, delta);
            }

            if (ModelState.IsValid && (rows.Count < 1 || rows.Count > 100))
                ModelState.AddModelError("adjustments", "Enter between 1 and 100 adjustments.");
            if (ModelState.IsValid)
            {
                try
                {
                    TempData["StockChanges"] = System.Text.Json.JsonSerializer.Serialize(await procedures.AdjustInventoryBatchAsync(rows));
                    return RedirectToAction("AdjustStock");
                }
                catch (BookstoreWorkflowException error)
                {
                    ModelState.AddModelError("adjustments", error.Message);
                }
            }

            return View(new List<StockChange>());
        }

        public async Task<ActionResult> Details(int id)
        {
            var book = await bookService.GetBookAsync(id);
            return View(new InventoryDetailsViewModel(book));
        }

        public async Task<ActionResult> Create()
        {
            var referenceDataItemDtos = await referenceDataService.GetAllReferenceDataAsync();
            return View("CreateUpdate", new InventoryCreateUpdateViewModel(referenceDataItemDtos));
        }

        [HttpPost]
        public async Task<ActionResult> Create(InventoryCreateUpdateViewModel model)
        {
            if (!ModelState.IsValid)
                return await InvalidCreateUpdateView(model);
            var dto = new CreateBookDto(model.Name, model.Author, model.SelectedBookTypeId, model.SelectedConditionId, model.SelectedGenreId, model.SelectedPublisherId, model.Year, model.ISBN, model.Summary, model.Price, model.Quantity, model.CoverImage?.OpenReadStream(), model.CoverImage?.FileName);
            var result = await bookService.AddAsync(dto);
            return await ProcessBookResultAsync(model, result, $"{model.Name} has been added to inventory");
        }

        public async Task<ActionResult> Update(int id)
        {
            var book = await bookService.GetBookAsync(id);
            var referenceDataDtos = await referenceDataService.GetAllReferenceDataAsync();
            return View("CreateUpdate", new InventoryCreateUpdateViewModel(referenceDataDtos, book));
        }

        [HttpPost]
        public async Task<ActionResult> Update(InventoryCreateUpdateViewModel model)
        {
            if (!ModelState.IsValid)
                return await InvalidCreateUpdateView(model);
            var dto = new UpdateBookDto(model.Id, model.Name, model.Author, model.SelectedBookTypeId, model.SelectedConditionId, model.SelectedGenreId, model.SelectedPublisherId, model.Year, model.ISBN, model.Summary, model.Price, model.Quantity, model.CoverImage?.OpenReadStream(), model.CoverImage?.FileName);
            var result = await bookService.UpdateAsync(dto);
            return await ProcessBookResultAsync(model, result, $"{model.Name} has been updated");
        }

        private async Task<ActionResult> ProcessBookResultAsync(InventoryCreateUpdateViewModel model, BookResult result, string successMessage)
        {
            if (result.IsSuccess)
            {
                TempData["Message"] = successMessage;
                return RedirectToAction("Index");
            }
            else
            {
                ModelState.AddModelError(nameof(model.CoverImage), result.ErrorMessage);
                return await InvalidCreateUpdateView(model);
            }
        }

        private async Task<ActionResult> InvalidCreateUpdateView(InventoryCreateUpdateViewModel model)
        {
            var referenceDataItemDtos = await referenceDataService.GetAllReferenceDataAsync();
            model.AddReferenceData(referenceDataItemDtos);
            return View("CreateUpdate", model);
        }
    }
}