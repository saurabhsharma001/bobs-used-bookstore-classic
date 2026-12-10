"""CloudFormation custom resource for the initial ATX PostgreSQL schema."""

import gzip
import json
import time
from urllib.request import Request, urlopen

import boto3
from botocore.exceptions import ClientError

# SCHEMA_ARTIFACT


def schema_statement():
    ddl = gzip.decompress(bytes.fromhex(SCHEMA_GZIP)).decode('utf-8')
    return f"""DO $bookstore_bootstrap$
DECLARE
    target_schema oid;
BEGIN
    PERFORM pg_catalog.pg_advisory_xact_lock(417591, 1);
    SELECT oid INTO target_schema FROM pg_catalog.pg_namespace
    WHERE nspname = 'bob_book_store_dbo';

    IF target_schema IS NULL THEN
        {ddl}
        COMMENT ON SCHEMA bob_book_store_dbo IS 'bookstore-bootstrap:{SCHEMA_SHA256}';
    ELSIF pg_catalog.obj_description(target_schema, 'pg_namespace')
          IS DISTINCT FROM 'bookstore-bootstrap:{SCHEMA_SHA256}' THEN
        RAISE EXCEPTION 'The target schema already exists with a different or missing bootstrap revision. Apply changes as an explicit migration.';
    END IF;

    IF (SELECT count(*) FROM pg_catalog.pg_tables WHERE schemaname = 'bob_book_store_dbo') < 11
       OR (SELECT count(DISTINCT p.proname) FROM pg_catalog.pg_proc p
           JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
           WHERE n.nspname = 'bob_book_store_dbo' AND p.prokind = 'p'
             AND p.proname IN ('searchbooks', 'getadmindashboard', 'updateofferstatus',
                               'adjustinventorybatch', 'placeorderfromcart')) <> 5 THEN
        RAISE EXCEPTION 'The target schema is missing one or more bookstore tables or procedures.';
    END IF;
END;
$bookstore_bootstrap$;"""


def apply_schema(properties):
    if properties['SchemaSha256'] != SCHEMA_SHA256:
        raise ValueError('The CloudFormation schema checksum does not match the bundled SQL.')
    client = boto3.client('rds-data')
    statement = schema_statement()
    retryable = {'HttpEndpointNotEnabledException', 'DatabaseResumingException',
                 'DatabaseUnavailableException'}
    for attempt in range(24):
        try:
            client.execute_statement(resourceArn=properties['ClusterArn'],
                                     secretArn=properties['SecretArn'],
                                     database=properties['DatabaseName'], sql=statement)
            return
        except ClientError as error:
            code = error.response['Error']['Code']
            if code not in retryable or attempt == 23:
                raise
            time.sleep(5)


def handler(event, context):
    physical_id = event.get('PhysicalResourceId') or event['StackId'] + '/bookstore-schema'
    status, reason = 'SUCCESS', 'Schema bootstrap complete.'
    try:
        if event['RequestType'] in {'Create', 'Update'}:
            apply_schema(event['ResourceProperties'])
    except Exception as error:
        print(f'Schema bootstrap failed: {error}', flush=True)
        status, reason = 'FAILED', f'Schema bootstrap failed. See Lambda log stream {context.log_stream_name}.'

    response = json.dumps({
        'Status': status,
        'Reason': reason,
        'PhysicalResourceId': physical_id,
        'StackId': event['StackId'],
        'RequestId': event['RequestId'],
        'LogicalResourceId': event['LogicalResourceId'],
        'Data': {'SchemaSha256': SCHEMA_SHA256},
    }).encode('utf-8')
    request = Request(event['ResponseURL'], data=response, method='PUT',
                      headers={'Content-Type': '', 'Content-Length': str(len(response))})
    with urlopen(request, timeout=10):
        pass
