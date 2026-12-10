ALTER TABLE bob_book_store_dbo.__migrationhistory ADD CONSTRAINT "pk_dbo.__migrationhistory" PRIMARY KEY (migrationid, contextkey);

ALTER TABLE bob_book_store_dbo.address ADD CONSTRAINT "pk_dbo.address" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_Address_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_edfd90b4$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_edfd90b4$;

DROP TRIGGER IF EXISTS trg_Address_rowversion ON bob_book_store_dbo.address;

CREATE TRIGGER trg_Address_rowversion BEFORE UPDATE ON bob_book_store_dbo.address FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_Address_rowversion_fn();

ALTER TABLE bob_book_store_dbo.book ADD CONSTRAINT "pk_dbo.book" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_Book_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_7462096e$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_7462096e$;

DROP TRIGGER IF EXISTS trg_Book_rowversion ON bob_book_store_dbo.book;

CREATE TRIGGER trg_Book_rowversion BEFORE UPDATE ON bob_book_store_dbo.book FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_Book_rowversion_fn();

ALTER TABLE bob_book_store_dbo.customer ADD CONSTRAINT "pk_dbo.customer" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_Customer_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_71079514$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_71079514$;

DROP TRIGGER IF EXISTS trg_Customer_rowversion ON bob_book_store_dbo.customer;

CREATE TRIGGER trg_Customer_rowversion BEFORE UPDATE ON bob_book_store_dbo.customer FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_Customer_rowversion_fn();

ALTER TABLE bob_book_store_dbo.offer ADD CONSTRAINT "pk_dbo.offer" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_Offer_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_24e3ba6f$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_24e3ba6f$;

DROP TRIGGER IF EXISTS trg_Offer_rowversion ON bob_book_store_dbo.offer;

CREATE TRIGGER trg_Offer_rowversion BEFORE UPDATE ON bob_book_store_dbo.offer FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_Offer_rowversion_fn();

ALTER TABLE bob_book_store_dbo."order" ADD CONSTRAINT "pk_dbo.order" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_Order_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_6ada072c$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_6ada072c$;

DROP TRIGGER IF EXISTS trg_Order_rowversion ON bob_book_store_dbo."order";

CREATE TRIGGER trg_Order_rowversion BEFORE UPDATE ON bob_book_store_dbo."order" FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_Order_rowversion_fn();

ALTER TABLE bob_book_store_dbo.orderitem ADD CONSTRAINT "pk_dbo.orderitem" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_OrderItem_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_898f56ac$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_898f56ac$;

DROP TRIGGER IF EXISTS trg_OrderItem_rowversion ON bob_book_store_dbo.orderitem;

CREATE TRIGGER trg_OrderItem_rowversion BEFORE UPDATE ON bob_book_store_dbo.orderitem FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_OrderItem_rowversion_fn();

ALTER TABLE bob_book_store_dbo.referencedata ADD CONSTRAINT "pk_dbo.referencedata" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_ReferenceData_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_bf661f29$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_bf661f29$;

DROP TRIGGER IF EXISTS trg_ReferenceData_rowversion ON bob_book_store_dbo.referencedata;

CREATE TRIGGER trg_ReferenceData_rowversion BEFORE UPDATE ON bob_book_store_dbo.referencedata FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_ReferenceData_rowversion_fn();

ALTER TABLE bob_book_store_dbo.shoppingcart ADD CONSTRAINT "pk_dbo.shoppingcart" PRIMARY KEY (id);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_ShoppingCart_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_1d7dd59d$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_1d7dd59d$;

DROP TRIGGER IF EXISTS trg_ShoppingCart_rowversion ON bob_book_store_dbo.shoppingcart;

CREATE TRIGGER trg_ShoppingCart_rowversion BEFORE UPDATE ON bob_book_store_dbo.shoppingcart FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_ShoppingCart_rowversion_fn();

ALTER TABLE bob_book_store_dbo.shoppingcartitem ADD CONSTRAINT "pk_dbo.shoppingcartitem" PRIMARY KEY (id, shoppingcartid);

CREATE OR REPLACE FUNCTION bob_book_store_dbo.trg_ShoppingCartItem_rowversion_fn()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = bob_book_store_dbo, public AS $rv_9a96c5e6$
BEGIN
    NEW.rowversion := nextval('bob_book_store_dbo.rowversion_seq');
    RETURN NEW;
END;
$rv_9a96c5e6$;

DROP TRIGGER IF EXISTS trg_ShoppingCartItem_rowversion ON bob_book_store_dbo.shoppingcartitem;

CREATE TRIGGER trg_ShoppingCartItem_rowversion BEFORE UPDATE ON bob_book_store_dbo.shoppingcartitem FOR EACH ROW EXECUTE FUNCTION bob_book_store_dbo.trg_ShoppingCartItem_rowversion_fn();

ALTER TABLE matches ADD PRIMARY KEY (id);

ALTER TABLE bob_book_store_dbo.offerstatushistory ADD PRIMARY KEY (id);

-- Source: IF TYPE_ID(N'dbo.InventoryAdjustment') IS NULL EXEC(N'CREATE TYPE dbo.InventoryAdjustment AS TABLE (...)')
-- Pattern 1021/1079: SQL Server table type -> PostgreSQL composite type. Consuming routines take
-- bob_book_store_dbo.inventoryadjustment[] and read it with unnest().
-- NOTE: a composite type cannot carry constraints; the source's PRIMARY KEY (BookId) and
-- NOT NULL on BookId / Delta must be enforced by the consuming routines.
DROP TYPE IF EXISTS bob_book_store_dbo.inventoryadjustment;

-- ============================================
-- DDL (tables, indexes, constraints)
-- ============================================
/****** Object:  Index [IX_CustomerId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX address_ix_customerid ON bob_book_store_dbo.address(customerid);

/****** Object:  Index [IX_BookTypeId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX book_ix_booktypeid ON bob_book_store_dbo.book(booktypeid);

/****** Object:  Index [IX_ConditionId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX book_ix_conditionid ON bob_book_store_dbo.book(conditionid);

/****** Object:  Index [IX_GenreId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX book_ix_genreid ON bob_book_store_dbo.book(genreid);

/****** Object:  Index [IX_PublisherId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX book_ix_publisherid ON bob_book_store_dbo.book(publisherid);

/****** Object:  Index [IX_Sub]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE UNIQUE INDEX customer_ix_sub ON bob_book_store_dbo.customer(sub);

/****** Object:  Index [IX_BookTypeId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX offer_ix_booktypeid ON bob_book_store_dbo.offer(booktypeid);

/****** Object:  Index [IX_ConditionId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX offer_ix_conditionid ON bob_book_store_dbo.offer(conditionid);

/****** Object:  Index [IX_CustomerId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX offer_ix_customerid ON bob_book_store_dbo.offer(customerid);

/****** Object:  Index [IX_GenreId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX offer_ix_genreid ON bob_book_store_dbo.offer(genreid);

/****** Object:  Index [IX_PublisherId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX offer_ix_publisherid ON bob_book_store_dbo.offer(publisherid);

/****** Object:  Index [IX_AddressId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX order_ix_addressid ON bob_book_store_dbo."order"(addressid);

/****** Object:  Index [IX_CustomerId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX order_ix_customerid ON bob_book_store_dbo."order"(customerid);

/****** Object:  Index [IX_BookId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX orderitem_ix_bookid ON bob_book_store_dbo.orderitem(bookid);

/****** Object:  Index [IX_OrderId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX orderitem_ix_orderid ON bob_book_store_dbo.orderitem(orderid);

/****** Object:  Index [IX_BookId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX shoppingcartitem_ix_bookid ON bob_book_store_dbo.shoppingcartitem(bookid);

/****** Object:  Index [IX_ShoppingCartId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE INDEX shoppingcartitem_ix_shoppingcartid ON bob_book_store_dbo.shoppingcartitem(shoppingcartid);

-- === pass3_batch0_converted.sql ===
DROP PROCEDURE IF EXISTS bob_book_store_dbo.searchbooks;

DROP PROCEDURE IF EXISTS bob_book_store_dbo.searchbooks;

CREATE OR REPLACE PROCEDURE bob_book_store_dbo.searchbooks(
    p_search TEXT,
    p_sort VARCHAR(16),
    p_pageindex INTEGER,
    p_pagesize INTEGER,
    INOUT p_totalcount INTEGER
)
LANGUAGE plpgsql
SET search_path = bob_book_store_dbo, public
AS $$
DECLARE
    v_orderby TEXT;
    v_offset BIGINT;
    v_sql TEXT;
    -- The T-SQL procedure returns the page as an implicit result set (PR033).
    -- It is returned here as the open cursor "searchbooks_result"; the caller
    -- reads it in the same transaction with: FETCH ALL FROM searchbooks_result;
    v_result REFCURSOR := 'searchbooks_result';
BEGIN
    IF p_pageindex < 1 OR p_pagesize < 1 THEN
        RAISE EXCEPTION USING MESSAGE = 'Invalid search page.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51000, 1);
    END IF;
    DROP TABLE IF EXISTS pg_temp.temp_matches;
    CREATE TEMP TABLE temp_matches (
        Id INTEGER NOT NULL,
        PRIMARY KEY (Id)
    ) ON COMMIT DROP;
    -- CHARINDEX('', x) = 0 in SQL Server, and the source collation is case-insensitive
    INSERT INTO temp_matches (Id)
    SELECT b.Id
    FROM bob_book_store_dbo.Book AS b
    JOIN bob_book_store_dbo.ReferenceData AS g ON g.Id = b.GenreId
    JOIN bob_book_store_dbo.ReferenceData AS t ON t.Id = b.BookTypeId
    JOIN bob_book_store_dbo.ReferenceData AS p ON p.Id = b.PublisherId
    WHERE p_search IS NULL
       OR (p_search <> '' AND (
              strpos(lower(b.Name::text), lower(p_search)) > 0 OR strpos(lower(b.Author::text), lower(p_search)) > 0
           OR strpos(lower(b.ISBN::text), lower(p_search)) > 0 OR strpos(lower(g.Text::text), lower(p_search)) > 0
           OR strpos(lower(t.Text::text), lower(p_search)) > 0 OR strpos(lower(p.Text::text), lower(p_search)) > 0));

    SELECT COUNT(*) INTO p_totalcount FROM temp_matches;

    v_orderby := CASE p_sort
        WHEN 'PriceAsc' THEN 'b.Price ASC NULLS FIRST, b.Id ASC NULLS FIRST'
        WHEN 'PriceDesc' THEN 'b.Price DESC NULLS LAST, b.Id ASC NULLS FIRST'
        ELSE 'b.Name ASC NULLS FIRST, b.Id ASC NULLS FIRST' END;
    v_offset := (CAST(p_pageindex AS BIGINT) - 1) * p_pagesize;
    v_sql := 'SELECT b.* FROM bob_book_store_dbo.Book b JOIN temp_matches m ON m.Id = b.Id ORDER BY '
        || v_orderby || ' OFFSET $1 ROWS FETCH NEXT $2 ROWS ONLY';
    -- a second call in the same transaction reuses the cursor name: close the earlier one
    IF EXISTS (SELECT 1 FROM pg_cursors WHERE name = 'searchbooks_result') THEN
        CLOSE v_result;
    END IF;
    OPEN v_result FOR EXECUTE v_sql USING v_offset, p_pagesize;
END;
$$;

DROP PROCEDURE IF EXISTS bob_book_store_dbo.getadmindashboard;

CREATE OR REPLACE PROCEDURE bob_book_store_dbo.getadmindashboard(
    p_asofutc TIMESTAMP(3),
    p_lowstockthreshold INTEGER,
    INOUT p_result_cursor1 REFCURSOR DEFAULT 'result_cursor1',
    INOUT p_result_cursor2 REFCURSOR DEFAULT 'result_cursor2'
)
LANGUAGE plpgsql
SET search_path = bob_book_store_dbo, public
AS $$
DECLARE
    v_monthstart DATE := make_date(CAST(EXTRACT(YEAR FROM p_asofutc)::integer AS INT), CAST(EXTRACT(MONTH FROM p_asofutc)::integer AS INT), 1);
BEGIN

    OPEN p_result_cursor1 FOR SELECT o.PendingOrders, o.PastDueOrders, o.OrdersThisMonth, o.OrdersTotal, f.PendingOffers, f.OffersThisMonth, f.OffersTotal, b.LowStock, b.OutOfStock, b.StockTotal FROM (SELECT COUNT(CASE WHEN OrderStatus = 0 THEN 1 END) AS PendingOrders, COUNT(CASE WHEN OrderStatus = 1 AND DeliveryDate < p_asofutc THEN 1 END) AS PastDueOrders, COUNT(CASE WHEN CreatedOn >= v_monthstart THEN 1 END) AS OrdersThisMonth, COUNT(*) AS OrdersTotal FROM bob_book_store_dbo."order") AS o CROSS JOIN (SELECT COUNT(CASE WHEN OfferStatus = 0 THEN 1 END) AS PendingOffers, COUNT(CASE WHEN CreatedOn >= v_monthstart THEN 1 END) AS OffersThisMonth, COUNT(*) AS OffersTotal FROM bob_book_store_dbo.Offer) AS f CROSS JOIN (SELECT COUNT(CASE WHEN Quantity > 0 AND Quantity < p_lowstockthreshold THEN 1 END) AS LowStock, COUNT(CASE WHEN Quantity = 0 THEN 1 END) AS OutOfStock, COUNT(*) AS StockTotal FROM bob_book_store_dbo.Book) AS b;
    OPEN p_result_cursor2 FOR SELECT b.Id AS BookId, b.Name AS BookName, sales.UnitsOrdered FROM (SELECT i.BookId, SUM(CAST(i.Quantity AS BIGINT)) AS UnitsOrdered FROM bob_book_store_dbo.OrderItem AS i JOIN bob_book_store_dbo."order" AS o ON o.Id = i.OrderId WHERE o.OrderStatus <> 4 GROUP BY i.BookId) AS sales JOIN bob_book_store_dbo.Book AS b ON b.Id = sales.BookId ORDER BY sales.UnitsOrdered DESC NULLS LAST, b.Id NULLS FIRST LIMIT 5;
END;
$$;

DROP PROCEDURE IF EXISTS bob_book_store_dbo.updateofferstatus;

CREATE OR REPLACE PROCEDURE bob_book_store_dbo.updateofferstatus(
    p_offerid INTEGER,
    p_expectedversion BYTEA,
    p_newstatus INTEGER,
    p_actor VARCHAR(450)
)
LANGUAGE plpgsql
SET search_path = bob_book_store_dbo, public
AS $$
DECLARE
    v_trancount INTEGER := 0;
    v_rowcount INTEGER;
    v_now TIMESTAMP(3) := (NOW() AT TIME ZONE 'UTC');
BEGIN
    DROP TABLE IF EXISTS pg_temp.temp_changes;
    CREATE TEMP TABLE temp_changes (OfferId INTEGER, PreviousStatus INTEGER, NewStatus INTEGER) ON COMMIT DROP;

    -- SET XACT_ABORT: PostgreSQL always aborts the transaction on an error
    IF NULLIF(p_actor, '') IS NULL THEN
        RAISE EXCEPTION USING MESSAGE = 'Offer changes require an authenticated actor.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51010, 1);
    END IF;
    BEGIN
        v_trancount := v_trancount + 1; -- BEGIN TRANSACTION
        WITH u AS (UPDATE bob_book_store_dbo.Offer SET OfferStatus = p_newstatus, UpdatedOn = v_now FROM (SELECT ctid AS deleted_ctid, OfferStatus AS deleted_offerstatus FROM bob_book_store_dbo.Offer) AS deleted_row WHERE deleted_row.deleted_ctid = Offer.ctid AND (Id = p_offerid AND RowVersion = ('x' || encode(p_expectedversion, 'hex'))::bit(64)::bigint AND ((OfferStatus = 0 AND p_newstatus IN (1, 4)) OR (OfferStatus = 1 AND p_newstatus = 2) OR (OfferStatus = 2 AND p_newstatus = 3))) RETURNING Offer.Id, deleted_row.deleted_offerstatus, Offer.OfferStatus) INSERT INTO temp_changes SELECT Id, deleted_offerstatus, OfferStatus FROM u;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        IF v_rowcount <> 1 THEN
            RAISE EXCEPTION USING MESSAGE = 'The offer changed or that status is unavailable. Refresh and try again.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51011, 1);
        END IF;
        INSERT INTO bob_book_store_dbo.OfferStatusHistory (OfferId, PreviousStatus, NewStatus, ChangedBy, ChangedOn) SELECT OfferId, PreviousStatus, NewStatus, p_actor, v_now FROM temp_changes;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        v_trancount := GREATEST(v_trancount - 1, 0);
        -- COMMIT TRANSACTION (managed by caller)
    EXCEPTION WHEN OTHERS THEN
        IF (CASE WHEN v_trancount > 0 THEN -1 ELSE 0 END) <> 0 THEN
            v_trancount := 0;
            -- ROLLBACK TRANSACTION: the handler's block rolled back the transaction
        END IF;
        RAISE;
    END;
END;
$$;

DROP PROCEDURE IF EXISTS bob_book_store_dbo.adjustinventorybatch;

CREATE OR REPLACE PROCEDURE bob_book_store_dbo.adjustinventorybatch(
    p_adjustments bob_book_store_dbo.inventoryadjustment[] DEFAULT ARRAY[]::bob_book_store_dbo.inventoryadjustment[],
    INOUT p_result_cursor REFCURSOR DEFAULT 'result_cursor'
)
LANGUAGE plpgsql
SET search_path = bob_book_store_dbo, public
AS $$
DECLARE
    v_trancount INTEGER := 0;
    v_rowcount INTEGER;
    v_count INTEGER;
BEGIN
    -- TVP materialization (composite array): p_adjustments bob_book_store_dbo.inventoryadjustment[] → temp_adjustments_a41387c9
    DROP TABLE IF EXISTS temp_adjustments_a41387c9;
    CREATE TEMP TABLE temp_adjustments_a41387c9 ON COMMIT DROP AS SELECT u.bookid::integer AS bookid, u.delta::integer AS delta FROM unnest(p_adjustments) AS u;
    DROP TABLE IF EXISTS pg_temp.temp_changes;
    CREATE TEMP TABLE temp_changes (BookId INTEGER, PreviousQuantity INTEGER, NewQuantity INTEGER) ON COMMIT DROP;

    -- SET XACT_ABORT: PostgreSQL always aborts the transaction on an error
    v_count := (SELECT COUNT(*) FROM temp_adjustments_a41387c9);
    IF NOT v_count BETWEEN 1 AND 100 OR EXISTS(SELECT 1 FROM temp_adjustments_a41387c9 WHERE Delta = 0 OR BookId <= 0) THEN
        RAISE EXCEPTION USING MESSAGE = 'Enter between 1 and 100 books with nonzero adjustments.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51012, 1);
    END IF;
    BEGIN
        v_trancount := v_trancount + 1; -- BEGIN TRANSACTION
        WITH u AS (UPDATE bob_book_store_dbo.Book AS b SET Quantity = CAST(CAST(b.Quantity AS BIGINT) + a.Delta AS INT), UpdatedOn = (NOW() AT TIME ZONE 'UTC') FROM temp_adjustments_a41387c9 AS a, (SELECT ctid AS deleted_ctid, Quantity AS deleted_quantity FROM bob_book_store_dbo.Book) AS deleted_row WHERE deleted_row.deleted_ctid = b.ctid AND (a.BookId = b.Id AND CAST(b.Quantity AS BIGINT) + a.Delta BETWEEN 0 AND 2147483647) RETURNING b.Id, deleted_row.deleted_quantity, b.Quantity) INSERT INTO temp_changes SELECT Id, deleted_quantity, Quantity FROM u;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        IF v_rowcount <> v_count THEN
            RAISE EXCEPTION USING MESSAGE = 'A book was missing or the adjustment would leave its stock outside the valid range. No stock was changed.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51013, 1);
        END IF;
        v_trancount := GREATEST(v_trancount - 1, 0);
        -- COMMIT TRANSACTION (managed by caller)
    EXCEPTION WHEN OTHERS THEN
        IF (CASE WHEN v_trancount > 0 THEN -1 ELSE 0 END) <> 0 THEN
            v_trancount := 0;
            -- ROLLBACK TRANSACTION: the handler's block rolled back the transaction
        END IF;
        RAISE;
    END;
    OPEN p_result_cursor FOR SELECT BookId, PreviousQuantity, NewQuantity FROM temp_changes ORDER BY BookId NULLS FIRST;
END;
$$;

DROP PROCEDURE IF EXISTS bob_book_store_dbo.placeorderfromcart;

CREATE OR REPLACE PROCEDURE bob_book_store_dbo.placeorderfromcart(
    p_customersub VARCHAR(450),
    p_correlationid TEXT,
    p_addressid INTEGER,
    p_deliverydate TIMESTAMP(3),
    INOUT p_orderid INTEGER
)
LANGUAGE plpgsql
SET search_path = bob_book_store_dbo, public
AS $$
DECLARE
    v_trancount INTEGER := 0;
    v_rowcount INTEGER;
    v_customerid INTEGER;
    v_cartid INTEGER;
    v_now TIMESTAMP(3);
BEGIN
    DROP TABLE IF EXISTS pg_temp.temp_items;
    CREATE TEMP TABLE temp_items (Id INTEGER, BookId INTEGER, Quantity INTEGER) ON COMMIT DROP;
    DROP TABLE IF EXISTS pg_temp.temp_neworder;
    CREATE TEMP TABLE temp_neworder (Id INTEGER) ON COMMIT DROP;
    DROP TABLE IF EXISTS pg_temp.temp_required;
    CREATE TEMP TABLE temp_required (BookId INTEGER, Quantity BIGINT) ON COMMIT DROP;

    -- SET XACT_ABORT: PostgreSQL always aborts the transaction on an error
    p_orderid := NULL;
    v_now := (NOW() AT TIME ZONE 'UTC');
    BEGIN
        v_trancount := v_trancount + 1; -- BEGIN TRANSACTION
        SELECT Id INTO v_customerid FROM bob_book_store_dbo.Customer WHERE Sub = p_customersub;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        IF NOT EXISTS(SELECT 1 FROM bob_book_store_dbo.Address WHERE Id = p_addressid AND CustomerId = v_customerid AND IsActive = 1 FOR SHARE) THEN
            RAISE EXCEPTION USING MESSAGE = 'Select an active delivery address from your account.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51014, 1);
        END IF;
        SELECT Id INTO v_cartid FROM bob_book_store_dbo.ShoppingCart WHERE CorrelationId = p_correlationid;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        DECLARE kept__1 v_cartid%TYPE := v_cartid; BEGIN SELECT Id INTO v_cartid FROM bob_book_store_dbo.ShoppingCart WHERE Id = v_cartid FOR UPDATE; IF NOT FOUND THEN v_cartid := kept__1; END IF; END;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        INSERT INTO temp_items (Id, BookId, Quantity) SELECT i.Id, i.BookId, i.Quantity FROM bob_book_store_dbo.ShoppingCartItem AS i JOIN bob_book_store_dbo.Book AS b ON b.Id = i.BookId WHERE i.ShoppingCartId = v_cartid AND i.WantToBuy = 1 AND b.Quantity > 0 FOR UPDATE OF i, b;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        IF NOT EXISTS(SELECT 1 FROM temp_items) THEN
            RAISE EXCEPTION USING MESSAGE = 'There are no in-stock items to order. Review your cart.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51015, 1);
        END IF;
        IF EXISTS(SELECT 1 FROM temp_items WHERE Quantity <= 0) THEN
            RAISE EXCEPTION USING MESSAGE = 'The cart contains an invalid quantity. Review your cart.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51016, 1);
        END IF;
        INSERT INTO temp_required SELECT BookId, SUM(CAST(Quantity AS BIGINT)) FROM temp_items GROUP BY BookId;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        UPDATE bob_book_store_dbo.Book AS b SET Quantity = CAST(b.Quantity - r.Quantity AS INT), UpdatedOn = v_now FROM temp_required AS r WHERE r.BookId = b.Id AND b.Quantity >= r.Quantity;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        IF v_rowcount <> (SELECT COUNT(*) FROM temp_required) THEN
            RAISE EXCEPTION USING MESSAGE = 'There is not enough stock to fill one or more cart lines. Review your quantities.', ERRCODE = 'P0001', DETAIL = format('error_number=%s;state=%s', 51017, 1);
        END IF;
        WITH i AS (INSERT INTO bob_book_store_dbo."order" (CustomerId, AddressId, DeliveryDate, OrderStatus, CreatedBy, CreatedOn, UpdatedOn) VALUES (v_customerid, p_addressid, p_deliverydate, 0, 'System', v_now, v_now) RETURNING Id) INSERT INTO temp_neworder SELECT Id FROM i;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        DECLARE kept__1 p_orderid%TYPE := p_orderid; BEGIN SELECT Id INTO p_orderid FROM temp_neworder; IF NOT FOUND THEN p_orderid := kept__1; END IF; END;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        INSERT INTO bob_book_store_dbo.OrderItem (OrderId, BookId, Quantity, CreatedBy, CreatedOn, UpdatedOn) SELECT p_orderid, BookId, Quantity, 'System', v_now, v_now FROM temp_items;
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        DELETE FROM bob_book_store_dbo.ShoppingCartItem AS i USING temp_items AS purchased WHERE purchased.Id = i.Id AND (i.ShoppingCartId = v_cartid);
        GET DIAGNOSTICS v_rowcount = ROW_COUNT;
        v_trancount := GREATEST(v_trancount - 1, 0);
        -- COMMIT TRANSACTION (managed by caller)
    EXCEPTION WHEN OTHERS THEN
        IF (CASE WHEN v_trancount > 0 THEN -1 ELSE 0 END) <> 0 THEN
            v_trancount := 0;
            -- ROLLBACK TRANSACTION: the handler's block rolled back the transaction
        END IF;
        RAISE;
    END;
END;
$$;

-- ============================================
-- Views (0)
-- ============================================
-- ============================================
-- Routines (procedures, functions)
-- ============================================
-- ============================================
-- Foreign Key Constraints (16)
-- ============================================
ALTER TABLE bob_book_store_dbo.address ADD CONSTRAINT "fk_dbo_address_dbo.customer_customerid" FOREIGN KEY (customerid) REFERENCES bob_book_store_dbo.customer (
    id
  ) ON DELETE CASCADE;

ALTER TABLE bob_book_store_dbo.book ADD CONSTRAINT "fk_dbo_book_dbo.referencedata_booktypeid" FOREIGN KEY (booktypeid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo.book ADD CONSTRAINT "fk_dbo_book_dbo.referencedata_conditionid" FOREIGN KEY (conditionid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo.book ADD CONSTRAINT "fk_dbo_book_dbo.referencedata_genreid" FOREIGN KEY (genreid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo.book ADD CONSTRAINT "fk_dbo_book_dbo.referencedata_publisherid" FOREIGN KEY (publisherid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo.offer ADD CONSTRAINT "fk_dbo_offer_dbo.customer_customerid" FOREIGN KEY (customerid) REFERENCES bob_book_store_dbo.customer (
    id
  ) ON DELETE CASCADE;

ALTER TABLE bob_book_store_dbo.offer ADD CONSTRAINT "fk_dbo_offer_dbo.referencedata_booktypeid" FOREIGN KEY (booktypeid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo.offer ADD CONSTRAINT "fk_dbo_offer_dbo.referencedata_conditionid" FOREIGN KEY (conditionid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo.offer ADD CONSTRAINT "fk_dbo_offer_dbo.referencedata_genreid" FOREIGN KEY (genreid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo.offer ADD CONSTRAINT "fk_dbo_offer_dbo.referencedata_publisherid" FOREIGN KEY (publisherid) REFERENCES bob_book_store_dbo.referencedata (
    id
  );

ALTER TABLE bob_book_store_dbo."order" ADD CONSTRAINT "fk_dbo_order_dbo.address_addressid" FOREIGN KEY (addressid) REFERENCES bob_book_store_dbo.address (
    id
  ) ON DELETE CASCADE;

ALTER TABLE bob_book_store_dbo."order" ADD CONSTRAINT "fk_dbo_order_dbo.customer_customerid" FOREIGN KEY (customerid) REFERENCES bob_book_store_dbo.customer (
    id
  );

ALTER TABLE bob_book_store_dbo.orderitem ADD CONSTRAINT "fk_dbo_orderitem_dbo.book_bookid" FOREIGN KEY (bookid) REFERENCES bob_book_store_dbo.book (
    id
  ) ON DELETE CASCADE;

ALTER TABLE bob_book_store_dbo.orderitem ADD CONSTRAINT "fk_dbo_orderitem_dbo.order_orderid" FOREIGN KEY (orderid) REFERENCES bob_book_store_dbo."order" (
    id
  ) ON DELETE CASCADE;

ALTER TABLE bob_book_store_dbo.shoppingcartitem ADD CONSTRAINT "fk_dbo_shoppingcartitem_dbo.book_bookid" FOREIGN KEY (bookid) REFERENCES bob_book_store_dbo.book (
    id
  ) ON DELETE CASCADE;

ALTER TABLE bob_book_store_dbo.shoppingcartitem ADD CONSTRAINT "fk_dbo_shoppingcartitem_dbo.shoppingcart_shoppingcartid" FOREIGN KEY (shoppingcartid) REFERENCES bob_book_store_dbo.shoppingcart (
    id
  ) ON DELETE CASCADE;

-- ============================================
-- Deferred FOREIGN KEY constraints (1)
-- ============================================
ALTER TABLE bob_book_store_dbo.offerstatushistory ADD CONSTRAINT fk_bob_book_store_dbo_offerstatushistory_offerid_1 FOREIGN KEY (offerid) REFERENCES bob_book_store_dbo.offer (id);
