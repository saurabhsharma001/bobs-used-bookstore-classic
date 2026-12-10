\set ON_ERROR_STOP on

-- Run with psql -f, passing one CSV-quoted JSON snapshot on standard input.
-- Snapshot keys are lower-case source table names, each containing an array of rows.
-- Row keys are lower-case column names. Encode SQL Server bit and rowversion as integers.
BEGIN;
SET LOCAL lock_timeout = '10s';

CREATE TEMP TABLE bookstore_migration_payload (snapshot jsonb NOT NULL) ON COMMIT DROP;
\copy bookstore_migration_payload FROM PSTDIN WITH (FORMAT CSV)

DO $bookstore_import$
DECLARE
    tables constant text[] := ARRAY[
        'referencedata', 'customer', 'address', 'book', 'offer',
        'offerstatushistory', 'order', 'orderitem', 'shoppingcart', 'shoppingcartitem'
    ];
    schema_name constant text := 'bob_book_store_dbo';
    source_data jsonb;
    table_name text;
    qualified_table text;
    identity_sequence text;
    target_has_data boolean;
    rows_loaded bigint;
    expected_count bigint;
    table_max bigint;
    max_rowversion bigint := 0;
BEGIN
    SELECT snapshot INTO STRICT source_data FROM bookstore_migration_payload;

    FOREACH table_name IN ARRAY tables LOOP
        IF jsonb_typeof(source_data -> table_name) IS DISTINCT FROM 'array' THEN
            RAISE EXCEPTION 'Missing or invalid source table %', table_name;
        END IF;
        qualified_table := format('%I.%I', schema_name, table_name);
        EXECUTE format('LOCK TABLE %s IN SHARE ROW EXCLUSIVE MODE', qualified_table);
        EXECUTE format('SELECT EXISTS (SELECT 1 FROM %s)', qualified_table) INTO target_has_data;
        IF target_has_data THEN
            RAISE EXCEPTION 'Target table % already has data', qualified_table;
        END IF;
    END LOOP;

    FOREACH table_name IN ARRAY tables LOOP
        qualified_table := format('%I.%I', schema_name, table_name);
        expected_count := jsonb_array_length(source_data -> table_name);
        EXECUTE format('INSERT INTO %1$s SELECT * FROM jsonb_populate_recordset(NULL::%1$s, $1)', qualified_table)
            USING source_data -> table_name;
        GET DIAGNOSTICS rows_loaded = ROW_COUNT;
        IF rows_loaded <> expected_count THEN
            RAISE EXCEPTION 'Expected % rows for %, loaded %', expected_count, qualified_table, rows_loaded;
        END IF;

        identity_sequence := pg_get_serial_sequence(qualified_table, 'id');
        EXECUTE format('SELECT COALESCE(max(id), 0) FROM %s', qualified_table) INTO table_max;
        EXECUTE format('ALTER SEQUENCE %s RESTART WITH %s', identity_sequence, table_max + 1);

        IF table_name <> 'offerstatushistory' THEN
            EXECUTE format('SELECT COALESCE(max(rowversion), 0) FROM %s', qualified_table) INTO table_max;
            max_rowversion := greatest(max_rowversion, table_max);
        END IF;
        RAISE NOTICE 'Loaded % rows into %', rows_loaded, qualified_table;
    END LOOP;

    EXECUTE format('ALTER SEQUENCE bob_book_store_dbo.rowversion_seq RESTART WITH %s', max_rowversion + 1);
END;
$bookstore_import$;

COMMIT;
