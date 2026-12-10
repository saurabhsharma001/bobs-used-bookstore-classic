using Bookstore.Domain.Books;
using Bookstore.Domain.ReferenceData;
using System.Collections.Generic;
using Microsoft.EntityFrameworkCore;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace Bookstore.Data
{
    // PORT-TODO
    // {"was": "System.Data.Entity.DropCreateDatabaseIfModelChanges`1", "note": "EF Core has no database initializers. This is now an explicit initializer: InitializeDatabase calls EnsureCreated and seeds plus installs the stored procedures only when it just created the database. EF6 also dropped and recreated the database when the model changed; EF Core does not, so schema changes now need a deliberate script or migration. Nothing calls InitializeDatabase yet: the original ran it on the context's first use. Call it only from a deliberate setup step (for example, a development-only start-up path), never on every start against the existing database.", "files": ["Bookstore.Web/App_Start/DependencyInjectionSetup.cs"]}
    public class BookstoreDbInitializer
    {
        public void InitializeDatabase(ApplicationDbContext context)
        {
            // EnsureCreated returns true only when it created the database; an existing database is left as is.
            if (context.Database.EnsureCreated())
            {
                Seed(context);
            }
        }

        protected virtual void Seed(ApplicationDbContext context)
        {
            var referenceDataItems = new List<ReferenceDataItem> {
                new ReferenceDataItem(ReferenceDataType.BookType, "Hardcover") { Id = 1 },
                new ReferenceDataItem(ReferenceDataType.BookType, "Trade Paperback") { Id = 2 },
                new ReferenceDataItem(ReferenceDataType.BookType, "Mass Market Paperback") { Id = 3 },

                new ReferenceDataItem(ReferenceDataType.Condition, "New") { Id = 4 },
                new ReferenceDataItem(ReferenceDataType.Condition, "Like New") { Id = 5 },
                new ReferenceDataItem(ReferenceDataType.Condition, "Good") { Id = 6 },
                new ReferenceDataItem(ReferenceDataType.Condition, "Acceptable") { Id = 7 },

                new ReferenceDataItem(ReferenceDataType.Genre, "Biographies") { Id = 8 },
                new ReferenceDataItem(ReferenceDataType.Genre, "Children's Books") { Id = 9 },
                new ReferenceDataItem( ReferenceDataType.Genre, "History") { Id = 10 },
                new ReferenceDataItem( ReferenceDataType.Genre, "Literature & Fiction") { Id = 11 },
                new ReferenceDataItem( ReferenceDataType.Genre, "Mystery, Thriller & Suspense") { Id = 12 },
                new ReferenceDataItem( ReferenceDataType.Genre, "Science Fiction & Fantasy") { Id = 13 },
                new ReferenceDataItem( ReferenceDataType.Genre, "Travel") { Id = 14 },

                new ReferenceDataItem( ReferenceDataType.Publisher, "Arcadia Books") { Id = 15 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Astral Publishing") { Id = 16 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Moonlight Publishing") { Id = 17 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Dreamscape Press") { Id = 18 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Enchanted Library") { Id = 19 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Fantasia House") { Id = 20 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Horizon Books") { Id = 21 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Infinity Press") { Id = 22 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Paradigm Publishing") { Id = 23 },
                new ReferenceDataItem( ReferenceDataType.Publisher, "Aurora Publishing") { Id = 24 }
           };

            // EF Core does not switch IDENTITY_INSERT on for explicit Ids. It is session-scoped and only one table
            // can have it on at a time, so keep the connection open and save each table separately.
            context.Database.OpenConnection();
            try
            {
                context.ReferenceData.AddRange(referenceDataItems);

                context.Database.ExecuteSqlRaw("SET IDENTITY_INSERT [dbo].[ReferenceData] ON");
                context.SaveChanges();
                context.Database.ExecuteSqlRaw("SET IDENTITY_INSERT [dbo].[ReferenceData] OFF");

                SeedBooks(context);
            }
            finally
            {
                context.Database.CloseConnection();
            }

            using (var resource = typeof(BookstoreDbInitializer).Assembly.GetManifestResourceStream("BookstoreProcedures.sql"))
            using (var reader = new StreamReader(resource))
            {
                // Keep the transaction in one outer command when MARS is enabled.
                // Execute each DDL batch in its own scope for CREATE OR ALTER PROCEDURE.
                var batches = Regex.Split(reader.ReadToEnd(), @"(?im)^GO[ \t]*\r?$")
                    .Where(batch => !string.IsNullOrWhiteSpace(batch)).ToArray();
                var definitions = batches.Skip(1).Take(batches.Length - 2)
                    .Select(batch => "EXEC sys.sp_executesql N'" + batch.Replace("'", "''") + "';");
                var migration = batches[0] + "\n" + string.Join("\n", definitions) + "\n" + batches.Last();
                // ExecuteSqlRaw passes the SQL through string.Format, so literal braces in the script are escaped.
                // With no ambient transaction, EF Core does not wrap the command in one (EF6: DoNotEnsureTransaction).
                context.Database.ExecuteSqlRaw(migration.Replace("{", "{{").Replace("}", "}}"));
            }
        }

        private static void SeedBooks(ApplicationDbContext context)
        {
            var books = new List<Book> {            
                new Book("2020: The Apocalypse", "Li Juan", "6556784356", 15, 1, 13, 5, 10.95M, 25, null, null, "/Content/Images/coverimages/apocalypse.png") { Id = 1 },
                new Book("Children Of Iron", "Nikki Wolf", "7665438976", 16, 1, 11, 6, 13.95M, 3, null, null, "/Content/Images/coverimages/childrenofiron.png") { Id = 2 },
                new Book("Gold In The Dark", "Richard Roe", "5442280765", 17, 1, 13, 5, 6.50M, 10, null, null, "/Content/Images/coverimages/goldinthedark.png") { Id = 3 },
                new Book("Leagues Of Smoke", "Pat Candella", "4556789542", 18, 2, 11, 7, 3M, 1, null, null, "/Content/Images/coverimages/leaguesofsmoke.png") { Id = 4 },
                new Book("Alone With The Stars", "Carlos Salazar", "4563358087", 19, 2, 12, 5, 15.95M, 5, null, null, "/Content/Images/coverimages/alonewiththestars.png") { Id = 5 },
                new Book("The Girl In The Polaroid", "Terri Whitlock", "2354435678", 20, 1, 12, 6, 8.25M, 2, null, null, "/Content/Images/coverimages/girlinthepolaroid.png") { Id = 6 },
                new Book("1001 Jokes", "Mary Major", "6554789632", 21, 2, 11, 5, 13.95M, 7, null, null, "/Content/Images/coverimages/1001jokes.png") { Id = 7 },
                new Book("My Search For Meaning", "Mateo Jackson", "4558786554", 22, 3, 8, 7, 5M, 15, null, null, "/Content/Images/coverimages/mysearchformeaning.png") { Id = 8 }
            };

            context.Book.AddRange(books);

            context.Database.ExecuteSqlRaw("SET IDENTITY_INSERT [dbo].[Book] ON");
            context.SaveChanges();
            context.Database.ExecuteSqlRaw("SET IDENTITY_INSERT [dbo].[Book] OFF");
        }
    }
}