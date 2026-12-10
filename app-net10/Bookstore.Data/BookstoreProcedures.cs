using Bookstore.Domain.Books;
using Bookstore.Domain.Offers;
using Bookstore.Domain.Orders;
using System;
using System.Collections.Generic;
using System.Data;
using System.Threading.Tasks;
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace Bookstore.Data
{
    public sealed class BookstoreProcedures
    {
        private readonly ApplicationDbContext dbContext;
        public BookstoreProcedures(ApplicationDbContext dbContext)
        {
            this.dbContext = dbContext;
        }

        public Task<AdminDashboard> GetAdminDashboardAsync()
        {
            return ExecuteAsync("dbo.GetAdminDashboard", async command =>
            {
                command.Parameters.Add("@AsOfUtc", SqlDbType.DateTime2).Value = DateTime.UtcNow;
                command.Parameters.Add("@LowStockThreshold", SqlDbType.Int).Value = Book.LowBookThreshold;
                using (var reader = await command.ExecuteReaderAsync())
                {
                    await reader.ReadAsync();
                    var dashboard = new AdminDashboard
                    {
                        PendingOrders = reader.GetInt32(reader.GetOrdinal("PendingOrders")),
                        PastDueOrders = reader.GetInt32(reader.GetOrdinal("PastDueOrders")),
                        OrdersThisMonth = reader.GetInt32(reader.GetOrdinal("OrdersThisMonth")),
                        OrdersTotal = reader.GetInt32(reader.GetOrdinal("OrdersTotal")),
                        PendingOffers = reader.GetInt32(reader.GetOrdinal("PendingOffers")),
                        OffersThisMonth = reader.GetInt32(reader.GetOrdinal("OffersThisMonth")),
                        OffersTotal = reader.GetInt32(reader.GetOrdinal("OffersTotal")),
                        LowStock = reader.GetInt32(reader.GetOrdinal("LowStock")),
                        OutOfStock = reader.GetInt32(reader.GetOrdinal("OutOfStock")),
                        StockTotal = reader.GetInt32(reader.GetOrdinal("StockTotal"))
                    };
                    await reader.NextResultAsync();
                    while (await reader.ReadAsync())
                    {
                        dashboard.TopBooks.Add(new TopBook { BookId = reader.GetInt32(0), Name = reader.IsDBNull(1) ? null : reader.GetString(1), UnitsOrdered = reader.GetInt64(2) });
                    }

                    return dashboard;
                }
            });
        }

        public Task UpdateOfferStatusAsync(UpdateOfferStatusDto dto)
        {
            return ExecuteAsync("dbo.UpdateOfferStatus", command =>
            {
                command.Parameters.Add("@OfferId", SqlDbType.Int).Value = dto.OfferId;
                command.Parameters.Add("@ExpectedVersion", SqlDbType.Binary, 8).Value = dto.ExpectedVersion;
                command.Parameters.Add("@NewStatus", SqlDbType.Int).Value = (int)dto.Status;
                command.Parameters.Add("@Actor", SqlDbType.NVarChar, 450).Value = (object)dto.Actor ?? DBNull.Value;
                return command.ExecuteNonQueryAsync();
            });
        }

        public Task<List<StockChange>> AdjustInventoryBatchAsync(IReadOnlyDictionary<int, int> adjustments)
        {
            return ExecuteAsync("dbo.AdjustInventoryBatch", async command =>
            {
                using (var rows = new DataTable())
                {
                    rows.Columns.Add("BookId", typeof(int));
                    rows.Columns.Add("Delta", typeof(int));
                    foreach (var adjustment in adjustments)
                        rows.Rows.Add(adjustment.Key, adjustment.Value);
                    var parameter = command.Parameters.Add("@Adjustments", SqlDbType.Structured);
                    parameter.TypeName = "dbo.InventoryAdjustment";
                    parameter.Value = rows;
                    using (var reader = await command.ExecuteReaderAsync())
                    {
                        var changes = new List<StockChange>();
                        while (await reader.ReadAsync())
                            changes.Add(new StockChange { BookId = reader.GetInt32(0), PreviousQuantity = reader.GetInt32(1), NewQuantity = reader.GetInt32(2) });
                        return changes;
                    }
                }
            });
        }

        public Task<int> PlaceOrderFromCartAsync(CreateOrderDto dto)
        {
            return ExecuteAsync("dbo.PlaceOrderFromCart", async command =>
            {
                command.Parameters.Add("@CustomerSub", SqlDbType.NVarChar, 450).Value = (object)dto.CustomerSub ?? DBNull.Value;
                command.Parameters.Add("@CorrelationId", SqlDbType.NVarChar, -1).Value = (object)dto.CorrelationId ?? DBNull.Value;
                command.Parameters.Add("@AddressId", SqlDbType.Int).Value = dto.AddressId;
                command.Parameters.Add("@DeliveryDate", SqlDbType.DateTime).Value = DateTime.Now.AddDays(7);
                var orderId = command.Parameters.Add("@OrderId", SqlDbType.Int);
                orderId.Direction = ParameterDirection.Output;
                await command.ExecuteNonQueryAsync();
                return (int)orderId.Value;
            });
        }

        private async Task<T> ExecuteAsync<T>(string procedure, Func<SqlCommand, Task<T>> execute)
        {
            var connection = (SqlConnection)dbContext.Database.GetDbConnection();
            var openedHere = connection.State == ConnectionState.Closed;
            try
            {
                if (openedHere)
                    await connection.OpenAsync();
                using (var command = connection.CreateCommand())
                {
                    command.CommandType = CommandType.StoredProcedure;
                    command.CommandText = procedure;
                    return await execute(command);
                }
            }
            catch (SqlException error)when (error.Number >= 51010 && error.Number <= 51017)
            {
                throw new BookstoreWorkflowException(error.Message, error);
            }
            finally
            {
                if (openedHere)
                    connection.Close();
            }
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