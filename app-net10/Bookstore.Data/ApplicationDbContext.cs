using System.ComponentModel.DataAnnotations.Schema;
using Bookstore.Domain.Addresses;
using Bookstore.Domain.Books;
using Bookstore.Domain.Carts;
using Bookstore.Domain.Customers;
using Bookstore.Domain.Offers;
using Bookstore.Domain.Orders;
using Bookstore.Domain.ReferenceData;
using Microsoft.EntityFrameworkCore;

namespace Bookstore.Data
{
    public class ApplicationDbContext : DbContext
    {
        // PORT-TODO
        // {"was": "System.Data.Entity.DbContext..ctor(string)", "note": "The context now takes DbContextOptions<ApplicationDbContext>. Register it in the web project's DI setup with options.UseSqlServer(connectionString from configuration 'BookstoreDatabaseConnection') instead of WithParameter(\"connectionString\", ...). Lazy loading is off because no navigation in this model is virtual (Address.Customer, Book.Publisher/BookType/Genre/Condition, Offer.Publisher/BookType/Genre/Condition/Customer, Order.Customer/Address/OrderItems, OrderItem.Order/Book, ShoppingCart.ShoppingCartItems, ShoppingCartItem.ShoppingCart/Book are all non-virtual), so UseLazyLoadingProxies is not needed and the existing Include calls must stay.", "files": ["Bookstore.Web/App_Start/DependencyInjectionSetup.cs"]}
        public ApplicationDbContext(DbContextOptions<ApplicationDbContext> options) : base(options)
        {
            ChangeTracker.LazyLoadingEnabled = false;
        }

        public DbSet<Address> Address { get; set; }

        public DbSet<Book> Book { get; set; }

        public DbSet<Customer> Customer { get; set; }

        public DbSet<Order> Order { get; set; }

        public DbSet<ShoppingCart> ShoppingCart { get; set; }

        public DbSet<OrderItem> OrderItem { get; set; }

        public DbSet<Offer> Offer { get; set; }

        public DbSet<ReferenceDataItem> ReferenceData { get; set; }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            // EF6's PluralizingTableNameConvention was removed in the original; EF Core does not pluralize,
            // so tables keep the DbSet / class names (Address, Book, Customer, Order, ...; ShoppingCartItem).

            modelBuilder.Entity<Customer>().Property(x => x.Sub).HasMaxLength(450).HasColumnType("nvarchar(450)");
            modelBuilder.Entity<Customer>().HasIndex(x => x.Sub).IsUnique();

            modelBuilder.Entity<Book>().HasOne(x => x.Publisher).WithMany().HasForeignKey(x => x.PublisherId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Book>().HasOne(x => x.BookType).WithMany().HasForeignKey(x => x.BookTypeId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Book>().HasOne(x => x.Genre).WithMany().HasForeignKey(x => x.GenreId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Book>().HasOne(x => x.Condition).WithMany().HasForeignKey(x => x.ConditionId).IsRequired().OnDelete(DeleteBehavior.Restrict);

            modelBuilder.Entity<Offer>().HasOne(x => x.Publisher).WithMany().HasForeignKey(x => x.PublisherId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Offer>().HasOne(x => x.BookType).WithMany().HasForeignKey(x => x.BookTypeId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Offer>().HasOne(x => x.Genre).WithMany().HasForeignKey(x => x.GenreId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Offer>().HasOne(x => x.Condition).WithMany().HasForeignKey(x => x.ConditionId).IsRequired().OnDelete(DeleteBehavior.Restrict);

            // EF6's HasRequired(x => x.Customer).WithMany() discovered Order.CustomerId as the FK by convention, so the column is CustomerId.
            modelBuilder.Entity<Order>().HasOne(x => x.Customer).WithMany().HasForeignKey(x => x.CustomerId).IsRequired().OnDelete(DeleteBehavior.Restrict);

            // Order.OrderItems is a read-only wrapper over the private "orderItems" list.
            modelBuilder.Entity<Order>().Navigation(x => x.OrderItems).HasField("orderItems").UsePropertyAccessMode(PropertyAccessMode.Field);

            // Update the Refernce Data Table to Match the modern version
            modelBuilder.Entity<ReferenceDataItem>().ToTable("ReferenceData");

            modelBuilder.Entity<ShoppingCartItem>().HasKey(x => new { x.Id, x.ShoppingCartId });
            modelBuilder.Entity<ShoppingCartItem>().Property(x => x.Id).ValueGeneratedOnAdd().UseIdentityColumn();

            // PORT-TODO
            // {"was": "System.Data.Entity.Database.SetInitializer", "note": "The original set BookstoreDbInitializer (DropCreateDatabaseIfModelChanges: drop/create schema, seed reference data/books with explicit Ids, run embedded BookstoreProcedures.sql) on first use. It is removed from OnModelCreating; BookstoreDbInitializer becomes an explicit initialization method that must be invoked deliberately (not on every start against an existing database).", "files": ["Bookstore.Data/BookstoreDbInitializer.cs", "Bookstore.Web/App_Start/DependencyInjectionSetup.cs"]}
        }
    }
}