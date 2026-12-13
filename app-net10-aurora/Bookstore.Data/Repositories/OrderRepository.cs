using Bookstore.Domain;
using Bookstore.Domain.Books;
using Bookstore.Domain.Orders;
using System;
using System.Collections.Generic;
using Microsoft.EntityFrameworkCore;
using System.Linq;
using System.Threading.Tasks;

namespace Bookstore.Data.Repositories
{
    public class OrderRepository : IOrderRepository
    {
        private readonly ApplicationDbContext dbContext;
        private readonly BookstoreProcedures procedures;

        public OrderRepository(ApplicationDbContext dbContext, BookstoreProcedures procedures)
        {
            this.dbContext = dbContext;
            this.procedures = procedures;
        }

        Task<int> IOrderRepository.PlaceOrderFromCartAsync(CreateOrderDto dto)
        {
            return procedures.PlaceOrderFromCartAsync(dto);
        }

        async Task<Order> IOrderRepository.GetAsync(int id)
        {
            return await dbContext.Order
                .Include(x => x.Customer)
                .Include(x => x.Address)
                .Include(x => x.OrderItems)
                    .ThenInclude(y => y.Book)
                        .ThenInclude(b => b.BookType)
                .Include(x => x.OrderItems)
                    .ThenInclude(y => y.Book)
                        .ThenInclude(b => b.Condition)
                .Include(x => x.OrderItems)
                    .ThenInclude(y => y.Book)
                        .ThenInclude(b => b.Genre)
                .Include(x => x.OrderItems)
                    .ThenInclude(y => y.Book)
                        .ThenInclude(b => b.Publisher)
                .SingleOrDefaultAsync(x => x.Id == id);
        }

        async Task<Order> IOrderRepository.GetAsync(int id, string sub)
        {
            return await dbContext.Order
                .Include(x => x.OrderItems).ThenInclude(item => item.Book)
                .SingleOrDefaultAsync(x => x.Id == id && x.Customer.Sub == sub);
        }

        async Task<IEnumerable<Book>> IOrderRepository.ListBestSellingBooksAsync(int count)
        {
            // EF Core cannot translate GroupBy(...).Select(g => g.FirstOrDefault().Book); rank the book ids in SQL,
            // then load those books and return them in rank order.
            var topBookIds = await dbContext.OrderItem
                .GroupBy(x => x.BookId)
                .OrderByDescending(x => x.Count())
                .Select(x => x.Key)
                .Take(count)
                .ToListAsync();

            var books = await dbContext.Book
                .Where(x => topBookIds.Contains(x.Id))
                .ToListAsync();

            var booksById = books.ToDictionary(x => x.Id);

            return topBookIds.Where(booksById.ContainsKey).Select(id => booksById[id]).ToList();
        }

        async Task<OrderStatistics> IOrderRepository.GetStatisticsAsync()
        {
            var startOfMonth = DateTime.UtcNow.StartOfMonth();

            // EF Core cannot translate GroupBy(x => 1) with conditional counts; run the counts directly.
            // An empty Order table gives zeros, which matches the service's fallback of new OrderStatistics().
            var pendingOrders = await dbContext.Order.CountAsync(y => y.OrderStatus == OrderStatus.Pending);
            // A local variable, not DateTime.UtcNow inside the query: Npgsql would translate that to a timestamptz
            // function call that does not compare with the timestamp column.
            var now = DateTime.UtcNow;
            var pastDueOrders = await dbContext.Order.CountAsync(y => y.OrderStatus == OrderStatus.Ordered && y.DeliveryDate < now);
            var ordersThisMonth = await dbContext.Order.CountAsync(y => y.CreatedOn >= startOfMonth);
            var ordersTotal = await dbContext.Order.CountAsync();

            return new OrderStatistics
            {
                PendingOrders = pendingOrders,
                PastDueOrders = pastDueOrders,
                OrdersThisMonth = ordersThisMonth,
                OrdersTotal = ordersTotal
            };
        }

        async Task<IPaginatedList<Order>> IOrderRepository.ListAsync(OrderFilters filters, int pageIndex, int pageSize)
        {
            var query = dbContext.Order.AsQueryable();

            if (filters.OrderStatusFilter.HasValue)
            {
                query = query.Where(x => x.OrderStatus == filters.OrderStatusFilter);
            }

            if (filters.OrderDateFromFilter.HasValue)
            {
                query = query.Where(x => x.CreatedOn >= filters.OrderDateFromFilter);
            }

            if (filters.OrderDateToFilter.HasValue)
            {
                var filterData = filters.OrderDateToFilter.Value.OneSecondToMidnight();
                query = query.Where(x => x.CreatedOn < filterData );
            }

            query = query
                .Include(x => x.Customer)
                .Include(x => x.OrderItems).ThenInclude(y => y.Book);

            var result = new PaginatedList<Order>(query, pageIndex, pageSize);

            await result.PopulateAsync();

            return result;
        }

        async Task<IEnumerable<Order>> IOrderRepository.ListAsync(string sub)
        {
            return await dbContext.Order
                .Include(x => x.OrderItems).ThenInclude(y => y.Book)
                .Where(x => x.Customer.Sub == sub)
                .ToListAsync();
        }

        async Task IOrderRepository.SaveChangesAsync()
        {
            await dbContext.SaveChangesAsync();
        }
    }
}