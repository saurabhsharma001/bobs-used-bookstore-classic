# Bookstore on .NET 10 and Aurora PostgreSQL

A copy of `app-net10` whose data layer targets Aurora PostgreSQL 16 instead of SQL Server. It is EF Core 10 with the Npgsql provider (`Npgsql.EntityFrameworkCore.PostgreSQL`). `app-net10` is unchanged.

## What changed from `app-net10`

| Area | Change |
|---|---|
| `Bookstore.Data` package references | `Microsoft.EntityFrameworkCore.SqlServer` and `Microsoft.Data.SqlClient` replaced by `Npgsql.EntityFrameworkCore.PostgreSQL`. |
| `ApplicationDbContext` | Maps to the schema AWS Transform generated (`bob_book_store_dbo`, lowercase table and column names, see `db-scripts/aurora-postgres`). `IsActive` and `WantToBuy` map to `numeric(1,0)`. `RowVersion` maps to the `bigint` column and keeps its 8-byte big-endian value in C#. `customer.sub` is `citext`. `DateTime` columns are `timestamp without time zone`. |
| `BookstoreProcedures` | Calls the five PostgreSQL procedures with `CALL`. Result sets come back as cursors and are fetched in the same transaction. The inventory table-valued parameter is sent as an array of the `inventoryadjustment` composite type. Business errors (`P0001`, error numbers 51010 to 51017) still surface as `BookstoreWorkflowException`. |
| `BookRepository`, `OfferRepository` | `Contains` filters use `ILIKE` so they stay case-insensitive. `SearchBooks` returns the page's ids and EF Core loads the books. |
| `BookstoreDbInitializer` | Seeds reference data and sample books only when `referencedata` is empty. It no longer creates the schema or installs procedures; `deploy/aurora` does that. |
| `Bookstore.Web` | `UseNpgsql`, and an Npgsql connection string in `appsettings.json`. |

Not changed: `Bookstore.Cdk` is the legacy SQL Server stack and is not used for Aurora. Use `deploy/aurora`.

## Connection string

The app reads `ConnectionStrings:BookstoreDatabaseConnection`, or the SSM parameter `/<AppName>/Database/ConnectionStrings/BookstoreDatabaseConnection` when `Services/Database` is `aws`. Use the Npgsql format, with TLS on Aurora:

```
Host=<writer endpoint>;Port=5432;Database=bookstore;Username=<app login>;Password=<password>;SSL Mode=VerifyFull;Root Certificate=<rds-global-bundle.pem>
```

Create a separate app login for it, as `deploy/aurora/README.md` describes. Do not use the admin secret. The login needs `USAGE` on schema `bob_book_store_dbo`, DML on its tables, `USAGE` on `rowversion_seq` and the identity sequences, and `EXECUTE` on the five procedures.

## Known differences from SQL Server

- The generated procedures compare `customer.sub` (citext) with a `varchar` parameter, which PostgreSQL compares case-sensitively. The app passes the stored value, so this has no effect today.
- `Include Error Detail` is off, so Npgsql hides `DETAIL`. The app then treats any `P0001` error as a workflow error and shows its message.
