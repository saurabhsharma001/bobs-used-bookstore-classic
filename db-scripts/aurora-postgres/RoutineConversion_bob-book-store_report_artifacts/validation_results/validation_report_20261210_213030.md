## 🏆 Executive Summary

### Migration Scores

> 📊 **Database Storage Objects Validation Score: 100.0%** · 📊 **Database Code Objects Validation Score: 100.0%** — 🟢 READY FOR PRODUCTION
>
> Production readiness is based on issue severity (see [Issue Clusters](#issue-clusters)): 🔴 = critical issues found, 🟡 = high-severity issues found, 🟢 = no critical or high-severity issues.

**Database Storage Objects** include tables and indexes. Constraint checks (primary keys, foreign keys, unique, check constraints) are reported separately in the Migration Overview table and are not rolled into the storage score.
**Database Code Objects** include views, stored procedures, functions, and triggers.

All source objects were loaded successfully. No critical or high-severity issues were found. All 11 tables, 109 columns, 17 indexes, 17 foreign keys and 5 stored procedures of the `bob-book-store` database are present in the PostgreSQL schema `bob_book_store_dbo` with matching structure. The SQL Server rowversion columns are emulated with a shared sequence and 9 update triggers. The main risks are: (1) some lookups and sort-option matches in two stored procedures became case-sensitive, where SQL Server compared case-insensitively; (2) application callers must change how they call the procedures, because result sets now come back through cursors, the table-valued parameter is now an array, and the rowversion token is now a number; and (3) the unique index on `customer.sub` now accepts more than one NULL.

### Migration Overview

> **Note:** The counts of tables, procedures, functions, views, and all objects is based on what could be loaded from the schema provided. In case there is discrepancy in expected vs observed counts, then that means there are issues with the schema file and those objects could not be loaded.

| Category | Total (MS SQL) | Total (PG) | Loaded Source (MS SQL) | Loaded Target (PG) | Missing | Extra | Coverage | Checks | 🟢 Pass (of loaded DB objects) | 🟡 Warn (of loaded DB objects) | 🔴 Fail (of loaded DB objects) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | ---: | :--- | :--- | :--- |
| **Overall** | **16** | **16** | **16** | **16** | **0** | **0** | **100.0%** |  | — | — | — |
| Tables | 11 | 11 | 11 | 11 | 0 | 0 | 100.0% | 11 | 100.0% | 0.0% | 0.0% |
| Columns | — | — | — | — | — | — | — | 109 | 100.0% | 0.0% | 0.0% |
| Constraints | — | — | — | — | — | — | — | 104 | 99.0% | 1.0% | 0.0% |
| Indexes | — | — | — | — | — | — | — | 17 | 100.0% | 0.0% | 0.0% |
| Triggers | 0 | 0 | 0 | 0 | 0 | 0 | 0.0% | 9 | 100.0% | 0.0% | 0.0% |
| Type Mappings | — | — | — | — | — | — | — | 109 | 100.0% | 0.0% | 0.0% |
| Procedures | 5 | 5 | 5 | 5 | 0 | 0 | 100.0% | 6 | 100.0% | 0.0% | 0.0% |

The source database has no user triggers, so the Triggers row shows 0 objects and a 0.0% coverage figure that does not apply. Its 9 checks cover the 9 PostgreSQL triggers that emulate SQL Server rowversion, and all 9 passed. The source also has **no views and no user-defined functions** (we confirmed this in `sys.views` and `sys.objects`), so those categories do not apply and are left out of the table. The PostgreSQL schema has 9 trigger functions, and they are the expected companions of the rowversion triggers.

### Issue Clusters

> 🔴 **0** critical · 🟠 **0** high · 🟡 **3** medium · 🟢 **1** low

| | Cluster |
|:--|:--------|
| 🟡 | Case-insensitive comparisons lost in 2 stored procedures (`placeorderfromcart`, `searchbooks`). SQL Server's `SQL_Latin1_General_CP1_CI_AS` collation is not reproduced: a `citext` column compared with a `varchar` parameter, a `text` column and a `CASE` on a `varchar` all compare case-sensitively. Fix by casting to `citext` or comparing with `lower()` |
| 🟡 | Calling conventions changed for all 5 stored procedures. Implicit result sets now come back as refcursors in 3 procedures, the table-valued parameter became a composite array, the rowversion token changed from `binary(8)` to `bigint`, and transaction control moved to the caller. The application data-access layer needs updating |
| 🟡 | NULL semantics of the unique index on `customer.sub` differ. SQL Server allows one NULL, PostgreSQL allows any number. Recreate the index with `NULLS NOT DISTINCT` |
| 🟢 | The `InventoryAdjustment` table type lost its PRIMARY KEY and NOT NULL rules when it became a composite type. Duplicate or NULL entries are still rejected, but later and with a different error message |
| | **Total (4 clusters)** |

> **How to read the scores:** The **Database Storage Objects Validation Score** and **Database Code Objects Validation Score** represent the percentage of **in-scope** source objects (detected in MSSQL) that passed validation. The denominator excludes source objects that failed to load from the source schema (they could not be validated and are listed in the section *Items that are not in the scores*), and excludes objects that were out of migration scope — those are counted separately under `out_of_migration_scope`. The Migration Overview combines object totals (from schema files), loaded counts (from database catalogs), and check-level quality (pass/warn/fail rates) in a single table. When "Total" exceeds "Loaded" for a category, it indicates schema load failures. Out-of-scope objects are not part of either number. A category that the Validator could not match by name shows `n/a — not scored` and is not part of either number. Categories like Columns, Constraints, and Type Mappings show "—" for coverage columns because they validate properties *within* migrated objects rather than top-level object existence — their quality is captured in the Checks columns.

**Production Readiness:** The grade is severity-driven: ANY critical issues → 🔴 NOT READY FOR PRODUCTION; no critical but ANY high issues → 🟡 CONDITIONAL; otherwise → 🟢 READY FOR PRODUCTION.

---

## 🔍 What Needs Immediate Attention

No finding blocks deployment. The three medium findings below change how the application sees the database, and they should be fixed or accounted for in the application before cut-over.

### 🟡 Case-Insensitive Comparisons Lost in Two Stored Procedures

The whole source database uses `SQL_Latin1_General_CP1_CI_AS`, so every string comparison in SQL Server ignores case and trailing spaces. The conversion kept this in `searchbooks`' text search, where it explicitly uses `lower()`. It did not keep it in three other places:

> **Affected objects** (3 comparisons in 2 procedures):
> - `bob_book_store_dbo.placeorderfromcart`: `WHERE Sub = p_customersub`. `sub` is `citext`, but the parameter is `varchar(450)`.
> - `bob_book_store_dbo.placeorderfromcart`: `WHERE CorrelationId = p_correlationid`. Both sides are `text`.
> - `bob_book_store_dbo.searchbooks`: `CASE p_sort WHEN 'PriceAsc' ...`.

We tested this on the live PostgreSQL 17 server. `'ABC-123'::citext = 'abc-123'::varchar(450)` returns **false**: PostgreSQL resolves the comparison as `text = text`, which also means the unique index on `sub` is not used. `CASE 'priceasc'::varchar WHEN 'PriceAsc'` falls through to the default branch. On SQL Server, the same expressions return *equal* and *matched*. SQL Server also treats `'abc '` as equal to `'abc'`, but PostgreSQL `text` does not.

> **Risk**: If the application passes a customer `sub` or cart correlation ID in a different case from the stored value, checkout fails with "Select an active delivery address from your account." or "There are no in-stock items to order." A sort option such as `priceasc` silently falls back to name order.

**Recommended fix** (edit these lines in the procedure bodies and redeploy with `CREATE OR REPLACE PROCEDURE`; the signatures stay the same):
```sql
-- placeorderfromcart: force a citext comparison (also lets customer_ix_sub be used)
SELECT Id INTO v_customerid FROM bob_book_store_dbo.Customer
 WHERE Sub = p_customersub::citext;

-- placeorderfromcart: case-insensitive cart lookup
SELECT Id INTO v_cartid FROM bob_book_store_dbo.ShoppingCart
 WHERE lower(CorrelationId) = lower(p_correlationid);

-- searchbooks: case-insensitive sort keyword
v_orderby := CASE lower(p_sort)
    WHEN 'priceasc'  THEN 'b.Price ASC NULLS FIRST, b.Id ASC NULLS FIRST'
    WHEN 'pricedesc' THEN 'b.Price DESC NULLS LAST, b.Id ASC NULLS FIRST'
    ELSE 'b.Name ASC NULLS FIRST, b.Id ASC NULLS FIRST' END;

-- Optional: support the cart lookup with an expression index
CREATE INDEX shoppingcart_ix_correlationid_lower
    ON bob_book_store_dbo.shoppingcart (lower(correlationid));
```

### 🟡 Stored Procedure Calling Conventions Changed

All 5 procedures loaded and their SQL parses and runs against the live tables. We ran the main queries of `getadmindashboard`, `searchbooks`, `updateofferstatus` and `placeorderfromcart` directly with sample values, and none of them errored. However, the way the application calls them has changed:

> **Affected objects** (5 total):
> - `getadmindashboard` returns its 2 result sets through `INOUT` refcursors `p_result_cursor1`/`p_result_cursor2`.
> - `adjustinventorybatch` returns its result set through `p_result_cursor` and takes `inventoryadjustment[]` instead of a table-valued parameter.
> - `searchbooks` returns its page through a cursor with the **fixed name** `searchbooks_result`, which is not one of its parameters.
> - `updateofferstatus` still takes the concurrency token as `bytea`, but the `rowversion` columns are now `bigint`.
> - `placeorderfromcart`, `updateofferstatus` and `adjustinventorybatch` no longer commit internally. The caller's transaction is now the unit of work.

> **Risk**: Data-access code written for SQL Server gets empty results, or "cursor does not exist" errors, unless it reads the cursors inside the same transaction. The cursors and the `ON COMMIT DROP` temp tables they read from disappear at commit. Calling `searchbooks` a second time in the same transaction while the first page's cursor is still open may be rejected when the procedure drops its temp table. We did not execute this case, so treat it as unverified, and commit or `CLOSE searchbooks_result` between calls.

**Recommended fix:** update the application calls as shown below.
```sql
BEGIN;
-- result sets via refcursor: read before COMMIT
CALL bob_book_store_dbo.getadmindashboard('2026-12-01 00:00:00', 5, 'dash1', 'dash2');
FETCH ALL FROM dash1;
FETCH ALL FROM dash2;

-- fixed cursor name for searchbooks
CALL bob_book_store_dbo.searchbooks('tolkien', 'PriceAsc', 1, 20, NULL);
FETCH ALL FROM searchbooks_result;

-- table-valued parameter -> array of composite values
CALL bob_book_store_dbo.adjustinventorybatch(
     ARRAY[ROW(1, 5), ROW(2, -1)]::bob_book_store_dbo.inventoryadjustment[], 'adj');
FETCH ALL FROM adj;
COMMIT;

-- rowversion token: send the bigint as the 8-byte big-endian value the procedure expects
CALL bob_book_store_dbo.updateofferstatus(
     42, (SELECT int8send(rowversion) FROM bob_book_store_dbo.offer WHERE id = 42), 1, 'admin@example.com');
```
We tested that `int8send(21)` produces `\x0000000000000015` and that the procedure's decoding returns `21` from it. If you use Entity Framework, map the `RowVersion` properties as `long` concurrency tokens instead of `byte[]`.

### 🟡 Unique Index on `customer.sub` Accepts Multiple NULLs

`IX_Sub` on the nullable `Customer.Sub` column became `customer_ix_sub` without `NULLS NOT DISTINCT`. SQL Server allows only one customer with a NULL `Sub`, but PostgreSQL allows any number. The case-insensitive uniqueness is correctly preserved by the `citext` type.

> **Risk**: The database will accept duplicate "anonymous" customer rows that SQL Server would have rejected.

**Recommended fix** (PostgreSQL 17 supports this natively):
```sql
DROP INDEX bob_book_store_dbo.customer_ix_sub;
CREATE UNIQUE INDEX customer_ix_sub
    ON bob_book_store_dbo.customer (sub) NULLS NOT DISTINCT;
```

---

## 📋 Additional Observations

- 🟢 **Table-type constraints (LOW)**: SQL Server's `dbo.InventoryAdjustment` has `PRIMARY KEY (BookId)` and `NOT NULL` on both columns. The PostgreSQL composite type `inventoryadjustment (bookid integer, delta integer)` cannot carry these rules. `adjustinventorybatch` still rejects duplicate or NULL entries through its row-count check, but with the message "A book was missing or the adjustment would leave its stock outside the valid range". The caller does not get an up-front parameter error. To restore an explicit check, add it after the array is unpacked into the temp table:
  ```sql
  IF EXISTS (SELECT 1 FROM temp_adjustments_a41387c9 WHERE bookid IS NULL OR delta IS NULL)
     OR EXISTS (SELECT 1 FROM temp_adjustments_a41387c9 GROUP BY bookid HAVING count(*) > 1) THEN
      RAISE EXCEPTION 'Each book may appear once, with a non-null adjustment.';
  END IF;
  ```
- **Stray temporary table `matches`**: The source script has a top-level `CREATE TABLE #Matches`, and the conversion faithfully turned it into `CREATE TEMPORARY TABLE IF NOT EXISTS matches`. It exists only in the session that ran the script, which is why a primary key appears in `pg_temp_5.matches` with no permanent SQL Server counterpart. It is harmless, but we recommend removing that statement from the deployment script.
- **Sequences after data load**: The identity sequences and `rowversion_seq` have already advanced during testing (for example, `order_id_seq` is at 2 and `rowversion_seq` is at 21). All tables are currently empty. After loading production data, reset the sequences with `SELECT setval('bob_book_store_dbo.book_id_seq', (SELECT COALESCE(max(id),1) FROM bob_book_store_dbo.book));` for each table. Also reset `rowversion_seq` above the largest migrated rowversion value.
- **Rowversion emulation**: SQL Server rowversion is read-only. The PostgreSQL `bigint` columns accept explicit values on `INSERT`, and only `UPDATE` is overridden by the triggers. Make sure the application never writes the column.
- **Sort order**: `ORDER BY b.Name` in `searchbooks` uses the database collation `en_US.utf8` rather than SQL Server's `SQL_Latin1_General_CP1_CI_AS`. The ordering of punctuation and of names that differ only in case can differ slightly. NULL ordering was correctly preserved with `NULLS FIRST`.

---

## 🔒 What We Could Not Verify

We inspected both catalogs, compared the source and target DDL statement by statement, and ran representative queries and expressions on both servers. All tables are empty, so data-level checks did not apply. Specific gaps:

- The stored procedures were not run end-to-end with `CALL`, because the assessment environment was read-only. Their component queries were run and resolve correctly, but locking (`FOR UPDATE`/`FOR SHARE`) and the re-call behaviour of `searchbooks` within one transaction were not tested.
- The application data-access layer was not examined. The impact of the cursor-based results and the `bigint` rowversion depends on how the application (apparently Entity Framework, given `__MigrationHistory`) calls the database.
- Case-sensitivity of ad-hoc application queries against the `text` columns (for example `email` or `username`) was outside what the schema alone can show.

---

## ✅ Recommended Action Plan

**🔴 Before any testing:**
1. Update `placeorderfromcart` and `searchbooks` to use the case-insensitive comparisons shown above (`p_customersub::citext`, `lower(CorrelationId) = lower(p_correlationid)`, `CASE lower(p_sort)`).
2. Recreate `customer_ix_sub` with `NULLS NOT DISTINCT`.

**🟡 Before go-live:**
3. Update the application to call each procedure inside an explicit transaction and `FETCH` its cursors (`dash1`/`dash2`, `adj`, `searchbooks_result`) before `COMMIT`.
4. Change the rowversion handling to `bigint` (`long` in .NET) and send it to `updateofferstatus` as `int8send(rowversion)`, or change that parameter to `bigint`.
5. Pass inventory adjustments as `inventoryadjustment[]` arrays, and optionally add the duplicate/NULL check shown above.
6. Remove the top-level `CREATE TEMPORARY TABLE IF NOT EXISTS matches` statement from the deployment script.

**🟢 Post-migration hardening:**
7. After the data load, `setval` every identity sequence and `rowversion_seq` to the current maximums.
8. Run end-to-end checkout, offer-status and inventory scenarios with mixed-case inputs to confirm the fixes.

---

## 📐 Scoring Methodology

**Migration Overview** provides a unified view combining object coverage (source vs migrated counts) with check-level quality (pass/warn/fail rates) across all major categories.

**Database Storage Objects Validation Score** and **Database Code Objects Validation Score** measure transformation completeness per object group. Each score is the percentage of **in-scope** source objects (detected in MSSQL) that passed validation checks. The denominator excludes source objects that failed to load from the source schema, because they could not be validated, and excludes objects that were out of migration scope — an object nothing had to be produced for is evidence neither way. Those are reported separately under `out_of_migration_scope`.

| Score | Categories Included |
|:------|:-------------------|
| Database Storage Objects Validation Score | Tables, Indexes |
| Database Code Objects Validation Score | Views, Procedures, Functions, Triggers |

**Issue Cluster Severity Levels:**

| Severity | Meaning |
|:---------|:--------|
| 🔴 Critical — systemic/unfixable requiring re-migration | Blocks production deployment |
| 🟠 High — runtime failure, missing objects, schema errors | Must be resolved before production |
| 🟡 Medium — behavioral difference | Should be reviewed and addressed |
| 🟢 Low — cosmetic or unlikely | Advisory, low risk |

Related issues sharing a root cause are grouped into a single cluster. This approach identifies the *number of distinct problems*, not the volume of affected objects — a single root cause that affects 100 objects is one problem, not 100.

**Production Readiness Grading:**
- 🔴 **NOT READY FOR PRODUCTION** — ANY critical issues present (critical_clusters > 0)
- 🟡 **CONDITIONAL** — No critical but ANY high issues present (high_clusters > 0)
- 🟢 **READY FOR PRODUCTION** — No critical or high-severity issues

The grading prioritizes issue severity. Even high validation scores do not override critical or high-severity issues that require immediate attention before production deployment.

---

> 📊 **Schema Migration Assessment (version 0.3b12)** · MSSQL → PostgreSQL · December 10, 2026 at 21:26 UTC


---

### Application Impact: Table-Valued Parameter Signature Change

**1 stored procedures** accepted MSSQL Table-Valued Parameters (TVPs). PostgreSQL has no table-valued parameters, so each TVP parameter was converted to a PostgreSQL **array** parameter (the procedure rebuilds the table internally from the array). The PostgreSQL schema is correct and is NOT a schema defect — but the procedure signature changed.

**Application code changes required:** Callers of these procedures must be updated to pass a PostgreSQL array instead of a table-valued parameter. Affected procedures:

  - `bob_book_store_dbo.adjustinventorybatch` — parameter(s): p_adjustments

```sql
-- Before (MSSQL): build and pass a table-valued parameter
DECLARE @codes AlertCode_Table;
INSERT INTO @codes VALUES (100), (200);
EXEC my_proc @Id = 42, @Codes = @codes;
-- After (PostgreSQL): pass an array
CALL my_proc(42, ARRAY[ROW(100), ROW(200)]::public.alertcode_table[]);
```

## Items that are not in the scores

The validation run did not include these items in the scores. The lists are for your review.

<details>
<summary>Objects of PostgreSQL extensions (3)</summary>

- public.geography_columns
- public.geometry_columns
- public.spatial_ref_sys

</details>
