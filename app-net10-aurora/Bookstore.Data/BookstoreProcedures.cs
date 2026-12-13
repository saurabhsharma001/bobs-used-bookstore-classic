using System;
using System.Collections.Generic;
using System.Data;
using System.Data.Common;
using System.Linq;
using System.Threading.Tasks;
using Bookstore.Domain.Books;
using Bookstore.Domain.Offers;
using Bookstore.Domain.Orders;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Npgsql;
using NpgsqlTypes;

namespace Bookstore.Data
{
    /// <summary>
    /// Calls the five bookstore procedures in the bob_book_store_dbo schema of Aurora PostgreSQL. They keep the
    /// contracts of the SQL Server procedures. Where a T-SQL procedure returned a result set, the PostgreSQL
    /// procedure returns an open cursor by name, and this class fetches it in the same transaction.
    /// </summary>
    public sealed class BookstoreProcedures
    {
        private const string Schema = ApplicationDbContext.SchemaName;
        private readonly ApplicationDbContext dbContext;

        public BookstoreProcedures(ApplicationDbContext dbContext)
        {
            this.dbContext = dbContext;
        }

        public Task<AdminDashboard> GetAdminDashboardAsync()
        {
            return ExecuteAsync(async (connection, transaction) =>
            {
                using (var command = CreateCommand(connection, transaction, $"CALL {Schema}.getadmindashboard(@asof, @low, @c1, @c2)"))
                {
                    command.Parameters.Add(new NpgsqlParameter("asof", NpgsqlDbType.Timestamp) { Value = DateTime.SpecifyKind(DateTime.UtcNow, DateTimeKind.Unspecified) });
                    command.Parameters.Add(new NpgsqlParameter("low", NpgsqlDbType.Integer) { Value = Book.LowBookThreshold });
                    command.Parameters.Add(new NpgsqlParameter("c1", NpgsqlDbType.Refcursor) { Value = "bookstore_dashboard_summary" });
                    command.Parameters.Add(new NpgsqlParameter("c2", NpgsqlDbType.Refcursor) { Value = "bookstore_dashboard_top_books" });
                    await command.ExecuteNonQueryAsync();
                }
                var dashboard = new AdminDashboard();
                using (var fetch = CreateCommand(connection, transaction, "FETCH ALL FROM bookstore_dashboard_summary"))
                using (var reader = await fetch.ExecuteReaderAsync())
                {
                    await reader.ReadAsync();
                    // COUNT returns bigint in PostgreSQL; the dashboard properties are int.
                    dashboard.PendingOrders = ToInt32(reader, "pendingorders");
                    dashboard.PastDueOrders = ToInt32(reader, "pastdueorders");
                    dashboard.OrdersThisMonth = ToInt32(reader, "ordersthismonth");
                    dashboard.OrdersTotal = ToInt32(reader, "orderstotal");
                    dashboard.PendingOffers = ToInt32(reader, "pendingoffers");
                    dashboard.OffersThisMonth = ToInt32(reader, "offersthismonth");
                    dashboard.OffersTotal = ToInt32(reader, "offerstotal");
                    dashboard.LowStock = ToInt32(reader, "lowstock");
                    dashboard.OutOfStock = ToInt32(reader, "outofstock");
                    dashboard.StockTotal = ToInt32(reader, "stocktotal");
                }
                using (var fetch = CreateCommand(connection, transaction, "FETCH ALL FROM bookstore_dashboard_top_books"))
                using (var reader = await fetch.ExecuteReaderAsync())
                {
                    while (await reader.ReadAsync())
                    {
                        // SUM(bigint) returns numeric in PostgreSQL.
                        dashboard.TopBooks.Add(new TopBook
                        {
                            BookId = reader.GetInt32(0),
                            Name = reader.IsDBNull(1) ? null : reader.GetString(1),
                            UnitsOrdered = Convert.ToInt64(reader.GetValue(2))
                        });
                    }
                }
                return dashboard;
            });
        }

        public Task UpdateOfferStatusAsync(UpdateOfferStatusDto dto)
        {
            return ExecuteAsync(async (connection, transaction) =>
            {
                using (var command = CreateCommand(connection, transaction, $"CALL {Schema}.updateofferstatus(@offerid, @expected, @status, @actor)"))
                {
                    command.Parameters.Add(new NpgsqlParameter("offerid", NpgsqlDbType.Integer) { Value = dto.OfferId });
                    command.Parameters.Add(new NpgsqlParameter("expected", NpgsqlDbType.Bytea) { Value = (object)dto.ExpectedVersion ?? DBNull.Value });
                    command.Parameters.Add(new NpgsqlParameter("status", NpgsqlDbType.Integer) { Value = (int)dto.Status });
                    command.Parameters.Add(new NpgsqlParameter("actor", NpgsqlDbType.Varchar) { Value = (object)dto.Actor ?? DBNull.Value });
                    await command.ExecuteNonQueryAsync();
                }
                return true;
            });
        }

        public Task<List<StockChange>> AdjustInventoryBatchAsync(IReadOnlyDictionary<int, int> adjustments)
        {
            return ExecuteAsync(async (connection, transaction) =>
            {
                // The T-SQL table-valued parameter becomes an array of the inventoryadjustment composite type. CALL
                // cannot take a subquery, so the array is sent as a PostgreSQL array literal of row literals,
                // {"(1,5)","(2,-1)"}, and cast to the array type. Only integers go into the literal.
                var literal = "{" + string.Join(",", adjustments.Select(x => "\"(" + x.Key.ToString(System.Globalization.CultureInfo.InvariantCulture) + "," + x.Value.ToString(System.Globalization.CultureInfo.InvariantCulture) + ")\"")) + "}";
                var sql = $"CALL {Schema}.adjustinventorybatch(@adjustments::{Schema}.inventoryadjustment[], @cursor)";
                using (var command = CreateCommand(connection, transaction, sql))
                {
                    command.Parameters.Add(new NpgsqlParameter("adjustments", NpgsqlDbType.Text) { Value = literal });
                    command.Parameters.Add(new NpgsqlParameter("cursor", NpgsqlDbType.Refcursor) { Value = "bookstore_stock_changes" });
                    await command.ExecuteNonQueryAsync();
                }
                var changes = new List<StockChange>();
                using (var fetch = CreateCommand(connection, transaction, "FETCH ALL FROM bookstore_stock_changes"))
                using (var reader = await fetch.ExecuteReaderAsync())
                {
                    while (await reader.ReadAsync())
                        changes.Add(new StockChange { BookId = reader.GetInt32(0), PreviousQuantity = reader.GetInt32(1), NewQuantity = reader.GetInt32(2) });
                }
                return changes;
            });
        }

        public Task<int> PlaceOrderFromCartAsync(CreateOrderDto dto)
        {
            return ExecuteAsync(async (connection, transaction) =>
            {
                using (var command = CreateCommand(connection, transaction, $"CALL {Schema}.placeorderfromcart(@sub, @correlation, @address, @delivery, @orderid)"))
                {
                    command.Parameters.Add(new NpgsqlParameter("sub", NpgsqlDbType.Varchar) { Value = (object)dto.CustomerSub ?? DBNull.Value });
                    command.Parameters.Add(new NpgsqlParameter("correlation", NpgsqlDbType.Text) { Value = (object)dto.CorrelationId ?? DBNull.Value });
                    command.Parameters.Add(new NpgsqlParameter("address", NpgsqlDbType.Integer) { Value = dto.AddressId });
                    command.Parameters.Add(new NpgsqlParameter("delivery", NpgsqlDbType.Timestamp) { Value = DateTime.SpecifyKind(DateTime.Now.AddDays(7), DateTimeKind.Unspecified) });
                    // INOUT parameter: the CALL returns one row holding its final value.
                    command.Parameters.Add(new NpgsqlParameter("orderid", NpgsqlDbType.Integer) { Value = DBNull.Value });
                    using (var reader = await command.ExecuteReaderAsync())
                    {
                        await reader.ReadAsync();
                        return reader.GetInt32(0);
                    }
                }
            });
        }

        /// <summary>
        /// Calls searchbooks and returns the ids of the requested page, in the page's sort order, with the total
        /// number of matches. The caller loads the books with EF Core.
        /// </summary>
        public Task<(List<int> BookIds, int TotalCount)> SearchBookIdsAsync(string search, string sort, int pageIndex, int pageSize)
        {
            return ExecuteAsync(async (connection, transaction) =>
            {
                int total;
                using (var command = CreateCommand(connection, transaction, $"CALL {Schema}.searchbooks(@search, @sort, @pageindex, @pagesize, @total)"))
                {
                    command.Parameters.Add(new NpgsqlParameter("search", NpgsqlDbType.Text) { Value = (object)search ?? DBNull.Value });
                    command.Parameters.Add(new NpgsqlParameter("sort", NpgsqlDbType.Varchar) { Value = (object)sort ?? DBNull.Value });
                    command.Parameters.Add(new NpgsqlParameter("pageindex", NpgsqlDbType.Integer) { Value = pageIndex });
                    command.Parameters.Add(new NpgsqlParameter("pagesize", NpgsqlDbType.Integer) { Value = pageSize });
                    command.Parameters.Add(new NpgsqlParameter("total", NpgsqlDbType.Integer) { Value = DBNull.Value });
                    using (var reader = await command.ExecuteReaderAsync())
                    {
                        await reader.ReadAsync();
                        total = reader.GetInt32(0);
                    }
                }
                var ids = new List<int>();
                // The procedure leaves the page open as the cursor "searchbooks_result".
                using (var fetch = CreateCommand(connection, transaction, "FETCH ALL FROM searchbooks_result"))
                using (var reader = await fetch.ExecuteReaderAsync())
                {
                    var id = reader.GetOrdinal("id");
                    while (await reader.ReadAsync())
                        ids.Add(reader.GetInt32(id));
                }
                return (ids, total);
            });
        }

        private static NpgsqlCommand CreateCommand(NpgsqlConnection connection, NpgsqlTransaction transaction, string text)
        {
            return new NpgsqlCommand(text, connection, transaction);
        }

        private static int ToInt32(DbDataReader reader, string column)
        {
            return Convert.ToInt32(reader.GetValue(reader.GetOrdinal(column)));
        }

        // Cursors returned by the procedures only live inside a transaction, so every call runs in one.
        // An open EF Core transaction is reused.
        private async Task<T> ExecuteAsync<T>(Func<NpgsqlConnection, NpgsqlTransaction, Task<T>> execute)
        {
            var connection = (NpgsqlConnection)dbContext.Database.GetDbConnection();
            var openedHere = connection.State == ConnectionState.Closed;
            try
            {
                if (openedHere)
                    await connection.OpenAsync();
                var ambient = dbContext.Database.CurrentTransaction?.GetDbTransaction() as NpgsqlTransaction;
                if (ambient != null)
                    return await execute(connection, ambient);
                using (var transaction = await connection.BeginTransactionAsync())
                {
                    var result = await execute(connection, transaction);
                    await transaction.CommitAsync();
                    return result;
                }
            }
            catch (PostgresException error) when (TryGetWorkflowErrorNumber(error, out _))
            {
                throw new BookstoreWorkflowException(error.MessageText, error);
            }
            finally
            {
                if (openedHere)
                    await connection.CloseAsync();
            }
        }

        // The procedures raise their business errors with SQLSTATE P0001 (RAISE EXCEPTION), a user-defined message,
        // and DETAIL 'error_number=510xx;state=n': the numbers the SQL Server procedures passed to THROW
        // (51010 to 51017). Npgsql redacts DETAIL unless the connection string sets "Include Error Detail", which
        // can expose row data in logs, so the number is read when present and otherwise the SQLSTATE decides.
        // The procedures raise no other P0001 errors, apart from searchbooks' invalid page check.
        private static bool TryGetWorkflowErrorNumber(PostgresException error, out int number)
        {
            number = 0;
            const string marker = "error_number=";
            if (error.SqlState != PostgresErrorCodes.RaiseException)
                return false;
            var start = error.Detail == null ? -1 : error.Detail.IndexOf(marker, StringComparison.Ordinal);
            if (start < 0)
                return true;
            start += marker.Length;
            var end = start;
            while (end < error.Detail.Length && char.IsDigit(error.Detail[end]))
                end++;
            return int.TryParse(error.Detail.Substring(start, end - start), out number) && number >= 51010 && number <= 51017;
        }
    }

    public sealed class BookstoreWorkflowException : Exception
    {
        public BookstoreWorkflowException(string message, Exception cause) : base(message, cause)
        {
        }
    }

    public sealed class AdminDashboard
    {
        public int PendingOrders { get; set; }
        public int PastDueOrders { get; set; }
        public int OrdersThisMonth { get; set; }
        public int OrdersTotal { get; set; }
        public int PendingOffers { get; set; }
        public int OffersThisMonth { get; set; }
        public int OffersTotal { get; set; }
        public int OutOfStock { get; set; }
        public int LowStock { get; set; }
        public int StockTotal { get; set; }
        public List<TopBook> TopBooks { get; } = new List<TopBook>();
    }

    public sealed class TopBook
    {
        public int BookId { get; set; }
        public string Name { get; set; }
        public long UnitsOrdered { get; set; }
    }

    [Serializable]
    public sealed class StockChange
    {
        public int BookId { get; set; }
        public int PreviousQuantity { get; set; }
        public int NewQuantity { get; set; }
    }
}