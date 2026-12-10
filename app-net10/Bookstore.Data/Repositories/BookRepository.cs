using Bookstore.Domain;
using Bookstore.Domain.Books;
using System;
using System.Collections;
using System.Collections.Generic;
using System.Data;
using Microsoft.EntityFrameworkCore;
using System.Linq;
using System.Threading.Tasks;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.Data.SqlClient;

namespace Bookstore.Data.Repositories
{
    public class BookRepository : IBookRepository
    {
        private readonly ApplicationDbContext dbContext;
        public BookRepository(ApplicationDbContext dbContext)
        {
            this.dbContext = dbContext;
        }

        async Task<Book> IBookRepository.GetAsync(int id)
        {
            return await dbContext.Book.Include("Genre").Include("Publisher").Include("BookType").Include("Condition").SingleAsync(x => x.Id == id);
        }

        async Task<IPaginatedList<Book>> IBookRepository.ListAsync(BookFilters filters, int pageIndex, int pageSize)
        {
            var query = dbContext.Book.AsQueryable();
            if (!string.IsNullOrWhiteSpace(filters.Name))
            {
                query = query.Where(x => x.Name.Contains(filters.Name));
            }

            if (!string.IsNullOrWhiteSpace(filters.Author))
            {
                query = query.Where(x => x.Author.Contains(filters.Author));
            }

            if (filters.ConditionId.HasValue)
            {
                query = query.Where(x => x.ConditionId == filters.ConditionId);
            }

            if (filters.BookTypeId.HasValue)
            {
                query = query.Where(x => x.BookTypeId == filters.BookTypeId);
            }

            if (filters.GenreId.HasValue)
            {
                query = query.Where(x => x.GenreId == filters.GenreId);
            }

            if (filters.PublisherId.HasValue)
            {
                query = query.Where(x => x.PublisherId == filters.PublisherId);
            }

            if (filters.LowStock)
            {
                query = query.Where(x => x.Quantity <= Book.LowBookThreshold);
            }

            query = query.Include(x => x.Genre).Include(x => x.Publisher).Include(x => x.BookType).Include(x => x.Condition);
            var result = new PaginatedList<Book>(query, pageIndex, pageSize);
            await result.PopulateAsync();
            return result;
        }

        async Task<IPaginatedList<Book>> IBookRepository.ListAsync(string searchString, string sortBy, int pageIndex, int pageSize)
        {
            pageIndex = Math.Max(1, pageIndex);
            pageSize = Math.Max(1, pageSize);
            var total = new SqlParameter("@TotalCount", SqlDbType.Int)
            {
                Direction = ParameterDirection.Output
            };
            // EXEC is not composable in EF Core: no LINQ operator that becomes SQL may follow FromSqlRaw.
            var items = await dbContext.Book.FromSqlRaw("EXEC dbo.SearchBooks @Search, @Sort, @PageIndex, @PageSize, @TotalCount OUTPUT", new SqlParameter("@Search", SqlDbType.NVarChar, -1) { Value = string.IsNullOrWhiteSpace(searchString) ? (object)DBNull.Value : searchString }, new SqlParameter("@Sort", SqlDbType.NVarChar, 16) { Value = (object)sortBy ?? DBNull.Value }, new SqlParameter("@PageIndex", pageIndex), new SqlParameter("@PageSize", pageSize), total).AsNoTracking().ToListAsync();
            // The OUTPUT value is only available once the result set has been fully read.
            return new PaginatedList<Book>(items, (int)total.Value, pageIndex, pageSize);
        }

        async Task IBookRepository.AddAsync(Book book)
        {
            await Task.Run(() => dbContext.Book.Add(book));
        }

        async Task IBookRepository.UpdateAsync(Book book)
        {
            var existing = await dbContext.Book.FindAsync(book.Id);
            dbContext.Entry(existing).CurrentValues.SetValues(book);
            if (string.IsNullOrWhiteSpace(book.CoverImageUrl))
            {
                dbContext.Entry(existing).Property(x => x.CoverImageUrl).IsModified = false;
            }
        }

        async Task IBookRepository.SaveChangesAsync()
        {
            await dbContext.SaveChangesAsync();
        }

        async Task<BookStatistics> IBookRepository.GetStatisticsAsync()
        {
            // EF Core cannot translate GroupBy(x => 1) with conditional counts; run the three counts directly.
            // An empty Book table gives zeros, which matches the service's fallback of new BookStatistics().
            var lowStock = await dbContext.Book.CountAsync(y => y.Quantity > 0 && y.Quantity < Book.LowBookThreshold);
            var outOfStock = await dbContext.Book.CountAsync(y => y.Quantity == 0);
            var stockTotal = await dbContext.Book.CountAsync();
            return new BookStatistics { LowStock = lowStock, OutOfStock = outOfStock, StockTotal = stockTotal };
        }
    }
}