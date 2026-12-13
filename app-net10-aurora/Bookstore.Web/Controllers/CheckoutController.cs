using Bookstore.Data;
using Bookstore.Domain.Addresses;
using Bookstore.Domain.Carts;
using Bookstore.Domain.Orders;
using Bookstore.Web.Helpers;
using Bookstore.Web.ViewModel.Checkout;
using System.Threading.Tasks;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.AspNetCore.Mvc;

using Microsoft.AspNetCore.Authorization;

using Microsoft.AspNetCore.Mvc.ModelBinding;

namespace Bookstore.Web.Controllers
{
    [Authorize]
    public class CheckoutController : Controller
    {
        private readonly IAddressService addressService;
        private readonly IShoppingCartService shoppingCartService;
        private readonly IOrderService orderService;
        public CheckoutController(IShoppingCartService shoppingCartService, IOrderService orderService, IAddressService addressService)
        {
            this.shoppingCartService = shoppingCartService;
            this.orderService = orderService;
            this.addressService = addressService;
        }

        public async Task<ActionResult> Index()
        {
            return View(await BuildCheckoutModelAsync());
        }

        [HttpPost, ValidateAntiForgeryToken]
        public async Task<ActionResult> Index(CheckoutIndexViewModel model)
        {
            if (ModelState.IsValid)
            {
                var dto = new CreateOrderDto(User.GetSub(), HttpContext.GetShoppingCartCorrelationId(), model.SelectedAddressId);
                try
                {
                    var orderId = await orderService.CreateOrderAsync(dto);
                    return RedirectToAction("Finished", new { orderId });
                }
                catch (BookstoreWorkflowException error)
                {
                    ModelState.AddModelError(string.Empty, error.Message);
                }
            }

            return View(await BuildCheckoutModelAsync());
        }

        public async Task<ActionResult> Finished(int orderId)
        {
            var order = await orderService.GetOrderAsync(orderId, User.GetSub());
            if (order == null)
                return NotFound();
            return View(new CheckoutFinishedViewModel(order));
        }

        private async Task<CheckoutIndexViewModel> BuildCheckoutModelAsync()
        {
            var correlationId = HttpContext.GetShoppingCartCorrelationId();
            var cart = await shoppingCartService.GetShoppingCartAsync(correlationId) ?? new ShoppingCart(correlationId);
            var addresses = await addressService.GetAddressesAsync(User.GetSub());
            return new CheckoutIndexViewModel(cart, addresses);
        }
    }
}