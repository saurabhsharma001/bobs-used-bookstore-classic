using System;
using System.Linq;
using Bookstore.Domain;
using Bookstore.Domain.Addresses;
using Bookstore.Domain.Books;
using Bookstore.Domain.Carts;
using Bookstore.Domain.Customers;
using Bookstore.Domain.Offers;
using Bookstore.Domain.Orders;
using Bookstore.Domain.ReferenceData;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace Bookstore.Data
{
    /// <summary>
    /// EF Core context for the Aurora PostgreSQL version of the bookstore. It maps onto the schema that
    /// AWS Transform generated from the SQL Server database (db-scripts/aurora-postgres): schema
    /// bob_book_store_dbo, with lowercase table and column names.
    /// </summary>
    public class ApplicationDbContext : DbContext
    {
        public const string SchemaName = "bob_book_store_dbo";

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

        protected override void ConfigureConventions(ModelConfigurationBuilder configurationBuilder)
        {
            // The converted columns are "timestamp without time zone". Npgsql refuses to write a DateTime of
            // Kind Utc or Local to that type, so values are written as Unspecified. They are read back as
            // Unspecified, as SQL Server's datetime did.
            configurationBuilder.Properties<DateTime>().HaveConversion<UtcDateTimeConverter>().HaveColumnType("timestamp without time zone");
            configurationBuilder.Properties<DateTime?>().HaveConversion<NullableUtcDateTimeConverter>().HaveColumnType("timestamp without time zone");
        }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            // customer.sub is citext, which keeps the case-insensitive lookups of the SQL Server collation.
            modelBuilder.Entity<Customer>().Property(x => x.Sub).HasColumnType("citext");
            modelBuilder.Entity<Customer>().HasIndex(x => x.Sub).IsUnique();

            modelBuilder.Entity<Book>().HasOne(x => x.Publisher).WithMany().HasForeignKey(x => x.PublisherId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Book>().HasOne(x => x.BookType).WithMany().HasForeignKey(x => x.BookTypeId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Book>().HasOne(x => x.Genre).WithMany().HasForeignKey(x => x.GenreId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Book>().HasOne(x => x.Condition).WithMany().HasForeignKey(x => x.ConditionId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Offer>().HasOne(x => x.Publisher).WithMany().HasForeignKey(x => x.PublisherId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Offer>().HasOne(x => x.BookType).WithMany().HasForeignKey(x => x.BookTypeId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Offer>().HasOne(x => x.Genre).WithMany().HasForeignKey(x => x.GenreId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Offer>().HasOne(x => x.Condition).WithMany().HasForeignKey(x => x.ConditionId).IsRequired().OnDelete(DeleteBehavior.Restrict);
            modelBuilder.Entity<Order>().HasOne(x => x.Customer).WithMany().HasForeignKey(x => x.CustomerId).IsRequired().OnDelete(DeleteBehavior.Restrict);

            // Order.OrderItems is a read-only wrapper over the private "orderItems" list.
            modelBuilder.Entity<Order>().Navigation(x => x.OrderItems).HasField("orderItems").UsePropertyAccessMode(PropertyAccessMode.Field);

            modelBuilder.Entity<ReferenceDataItem>().ToTable("ReferenceData");

            modelBuilder.Entity<ShoppingCartItem>().HasKey(x => new { x.Id, x.ShoppingCartId });
            modelBuilder.Entity<ShoppingCartItem>().Property(x => x.Id).ValueGeneratedOnAdd().UseIdentityByDefaultColumn();

            // Boolean flags are numeric(1,0) 0/1 columns in the converted schema.
            var boolToNumeric = new BoolToZeroOneConverter<decimal>();
            modelBuilder.Entity<Address>().Property(x => x.IsActive).HasConversion(boolToNumeric).HasColumnType("numeric(1,0)");
            modelBuilder.Entity<ShoppingCartItem>().Property(x => x.WantToBuy).HasConversion(boolToNumeric).HasColumnType("numeric(1,0)");

            // SQL Server rowversion became a bigint filled from rowversion_seq: by default on insert and by a
            // BEFORE UPDATE trigger on update. The application still sees the 8-byte big-endian value it saw
            // as a SQL Server rowversion, which is also what the updateofferstatus procedure expects.
            foreach (var entityType in modelBuilder.Model.GetEntityTypes().Where(x => typeof(Entity).IsAssignableFrom(x.ClrType)).ToList())
            {
                modelBuilder.Entity(entityType.ClrType).Property(nameof(Entity.RowVersion))
                    .HasConversion(new ValueConverter<byte[], long>(
                        v => RowVersionToLong(v),
                        v => LongToRowVersion(v)))
                    .HasColumnType("bigint")
                    .IsConcurrencyToken()
                    .ValueGeneratedOnAddOrUpdate();
            }

            // The converted schema names every table and column in lowercase.
            foreach (var entityType in modelBuilder.Model.GetEntityTypes())
            {
                entityType.SetSchema(SchemaName);
                entityType.SetTableName(entityType.GetTableName().ToLowerInvariant());
                foreach (var property in entityType.GetProperties())
                {
                    property.SetColumnName(property.GetColumnName().ToLowerInvariant());
                }
            }
        }

        internal static long RowVersionToLong(byte[] value)
        {
            if (value == null || value.Length != 8)
            {
                throw new ArgumentException("A row version must be 8 bytes.");
            }
            long result = 0;
            foreach (var b in value)
            {
                result = (result << 8) | b;
            }
            return result;
        }

        internal static byte[] LongToRowVersion(long value)
        {
            var bytes = new byte[8];
            for (var i = 7; i >= 0; i--)
            {
                bytes[i] = (byte)(value & 0xFF);
                value >>= 8;
            }
            return bytes;
        }

        public sealed class UtcDateTimeConverter : ValueConverter<DateTime, DateTime>
        {
            public UtcDateTimeConverter() : base(v => DateTime.SpecifyKind(v, DateTimeKind.Unspecified), v => v)
            {
            }
        }

        public sealed class NullableUtcDateTimeConverter : ValueConverter<DateTime?, DateTime?>
        {
            public NullableUtcDateTimeConverter() : base(
                v => v.HasValue ? DateTime.SpecifyKind(v.Value, DateTimeKind.Unspecified) : v,
                v => v)
            {
            }
        }
    }
}
