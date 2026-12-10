using System;
using System.Collections.Generic;
using System.Threading.Tasks;

namespace Bookstore.Domain.Orders
{
    public interface IOrderService
    {
        Task<IPaginatedList<Order>> GetOrdersAsync(OrderFilters filters, int pageIndex = 1, int pageSize = 10);

        Task<IEnumerable<Order>> GetOrdersAsync(string sub);

        Task<Order> GetOrderAsync(int id);

        Task<Order> GetOrderAsync(int id, string customerSub);

        Task<OrderStatistics> GetStatisticsAsync();

        Task<int> CreateOrderAsync(CreateOrderDto createOrderDto);

        Task UpdateOrderStatusAsync(UpdateOrderStatusDto updateOrderStatusDto);

        Task CancelOrderAsync(CancelOrderDto cancelOrderDto);

    }

    public class OrderService : IOrderService
    {
        private readonly IOrderRepository orderRepository;
        public OrderService(IOrderRepository orderRepository)
        {
            this.orderRepository = orderRepository;
        }

        public async Task<IPaginatedList<Order>> GetOrdersAsync(OrderFilters filters, int pageIndex = 1, int pageSize = 10)
        {
            return await orderRepository.ListAsync(filters, pageIndex, pageSize);
        }

        public async Task<IEnumerable<Order>> GetOrdersAsync(string sub)
        {
            return await orderRepository.ListAsync(sub);
        }

        public async Task<Order> GetOrderAsync(int id)
        {
            return await orderRepository.GetAsync(id);
        }

        public async Task<OrderStatistics> GetStatisticsAsync()
        {
            return (await orderRepository.GetStatisticsAsync()) ?? new OrderStatistics();
        }

        public Task<Order> GetOrderAsync(int id, string customerSub)
        {
            return orderRepository.GetAsync(id, customerSub);
        }

        public Task<int> CreateOrderAsync(CreateOrderDto dto)
        {
            return orderRepository.PlaceOrderFromCartAsync(dto);
        }

        public async Task UpdateOrderStatusAsync(UpdateOrderStatusDto dto)
        {
            var order = await orderRepository.GetAsync(dto.OrderId);

            order.OrderStatus = dto.OrderStatus;

            order.UpdatedOn = DateTime.UtcNow;

            await orderRepository.SaveChangesAsync();
        }

        public async Task CancelOrderAsync(CancelOrderDto dto)
        {
            var order = await orderRepository.GetAsync(dto.OrderId, dto.CustomerSub);

            if (order == null) return;

            order.OrderStatus = OrderStatus.Cancelled;

            await orderRepository.SaveChangesAsync();
        }
    }
}