"""CloudFormation custom resource that creates the bookstore app login on Aurora PostgreSQL."""
import json
import re
import time
from urllib.request import Request, urlopen
import boto3
from botocore.exceptions import ClientError

SCHEMA = 'bob_book_store_dbo'
RETRYABLE = {'HttpEndpointNotEnabledException', 'DatabaseResumingException', 'DatabaseUnavailableException'}


def execute(client, properties, sql):
    for attempt in range(24):
        try:
            client.execute_statement(resourceArn=properties['ClusterArn'], secretArn=properties['MasterSecretArn'],
                                     database=properties['DatabaseName'], sql=sql)
            return
        except ClientError as error:
            if error.response['Error']['Code'] not in RETRYABLE or attempt == 23:
                raise
            time.sleep(5)


def grants(login, database):
    return [
        f'GRANT CONNECT ON DATABASE "{database}" TO {login}',
        f'GRANT USAGE ON SCHEMA {SCHEMA} TO {login}',
        f'GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA {SCHEMA} TO {login}',
        f'GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA {SCHEMA} TO {login}',
        f'GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA {SCHEMA} TO {login}',
    ]


def create_login(properties):
    login, database = properties['LoginName'], properties['DatabaseName']
    if not re.fullmatch(r'[a-z][a-z0-9_]{2,30}', login) or not re.fullmatch(r'[A-Za-z0-9_]{1,63}', database):
        raise ValueError('Invalid login or database name.')
    password = boto3.client('secretsmanager').get_secret_value(SecretId=properties['AppSecretArn'])['SecretString']
    if not re.fullmatch(r'[A-Za-z0-9]{32,}', password):
        raise ValueError('The app login password must be alphanumeric.')
    client = boto3.client('rds-data')
    execute(client, properties, f"""DO $bookstore_login$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = '{login}') THEN
        CREATE ROLE {login} LOGIN PASSWORD '{password}' NOSUPERUSER NOCREATEDB NOCREATEROLE;
    ELSE
        ALTER ROLE {login} LOGIN PASSWORD '{password}';
    END IF;
END;
$bookstore_login$""")
    for statement in grants(login, database):
        execute(client, properties, statement)


def drop_login(properties):
    login = properties['LoginName']
    if not re.fullmatch(r'[a-z][a-z0-9_]{2,30}', login):
        return
    client = boto3.client('rds-data')
    for statement in (f'DROP OWNED BY {login}', f'DROP ROLE IF EXISTS {login}'):
        try:
            execute(client, properties, statement)
        except ClientError as error:
            print(f'Cleanup statement failed: {error}', flush=True)


def handler(event, context):
    physical_id = event.get('PhysicalResourceId') or event['StackId'] + '/bookstore-app-login'
    status, reason = 'SUCCESS', 'App login ready.'
    try:
        if event['RequestType'] in {'Create', 'Update'}:
            create_login(event['ResourceProperties'])
        elif event['RequestType'] == 'Delete':
            drop_login(event['ResourceProperties'])
    except Exception as error:
        print(f'Database setup failed: {error}', flush=True)
        status, reason = 'FAILED', f'Database setup failed. See Lambda log stream {context.log_stream_name}.'
    response = json.dumps({
        'Status': status,
        'Reason': reason,
        'PhysicalResourceId': physical_id,
        'StackId': event['StackId'],
        'RequestId': event['RequestId'],
        'LogicalResourceId': event['LogicalResourceId'],
    }).encode('utf-8')
    request = Request(event['ResponseURL'], data=response, method='PUT',
                      headers={'Content-Type': '', 'Content-Length': str(len(response))})
    with urlopen(request, timeout=10):
        pass
