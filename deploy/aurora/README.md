# Aurora PostgreSQL migration target

This companion stack creates a `bookstore` database in the Classic VPC and loads the initial AWS Transform schema, `bob_book_store_dbo`. It creates two isolated database subnets in separate Availability Zones and one private Aurora PostgreSQL 16 Serverless v2 writer. For laptop database access, forward through the bookstore host.

The cluster requires TLS, encrypts storage, retains automated backups for seven days, and manages the `bookstore_admin` password in Secrets Manager. Aurora accepts TCP 5432 from the bookstore host security group. The stack adds a matching egress rule to that group, with the Aurora security group as its destination.

## Deploy the database

Run from the full repository checkout with AWS CLI v2, Python 3, and access to describe the Classic stack and deploy its Aurora companion, including its Lambda role, in the same account and Region.

```bash
export AWS_PROFILE='your-profile'
export AWS_ACCOUNT_ID='your-account-id'
export AWS_REGION=us-east-2

bash deploy/aurora/deploy.sh "$AWS_PROFILE" "$AWS_ACCOUNT_ID" "$AWS_REGION"
```

The script reads VPC and host details from `bookstore-classic`, selects the regional default PostgreSQL 16 minor version that supports scale to zero, and checks Serverless v2 availability in two zones. Optionally pass the Classic and Aurora stack names as arguments four and five. Set `AURORA_ENGINE_VERSION` to pin a supported 16.x version. The default database CIDRs use the two remaining `/26` ranges in the Classic VPC. If these ranges are already in use, set `AURORA_SUBNET_CIDR_A` and `AURORA_SUBNET_CIDR_B` to two unused ranges within that VPC.

`deploy.sh` renders the CloudFormation template with the complete deployment SQL selected by the [AWS Transform manifest](../../db-scripts/aurora-postgres/manifest.json). After the writer is available, CloudFormation calls a Lambda that applies the SQL as a single PostgreSQL transaction through the IAM-authenticated RDS Data API. The Lambda role can execute statements only on this cluster and access only its managed admin secret. A successful deployment reports `SchemaSha256` in the stack outputs.

An unchanged schema can safely be retried. An existing schema with a different or missing checksum requires an explicit migration. Keep the bundled SQL as the initial schema for this stack, and apply later schema changes as versioned migrations.

One writer is sized for the demo. The configured range is 0–2 ACUs, with auto-pause after 15 minutes of inactivity when Aurora's pause conditions are met. Expect slower first connections after a pause, and storage, snapshots, and secret charges while compute is paused. A busy app or open database sessions can keep the writer active.

## Connect from a laptop

Install `psql` and the Session Manager plugin. Use the stack outputs and keep the tunnel open in its own terminal. If you used custom stack names, substitute them below.

```bash
AURORA_HOST=$(aws cloudformation describe-stacks --stack-name bookstore-aurora \
  --query "Stacks[0].Outputs[?OutputKey=='WriterEndpoint'].OutputValue | [0]" --output text)
BOOKSTORE_HOST=$(aws cloudformation describe-stacks --stack-name bookstore-classic \
  --query "Stacks[0].Outputs[?OutputKey=='InstanceId'].OutputValue | [0]" --output text)
printf 'Aurora endpoint: %s\n' "$AURORA_HOST"
aws ssm start-session --target "$BOOKSTORE_HOST" \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters "host=$AURORA_HOST,portNumber=5432,localPortNumber=15432"
```

In another terminal on your laptop, set `AURORA_HOST` to the printed endpoint. Download the [Amazon RDS global CA bundle](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.SSL.html#UsingWithRDS.SSL.CertificatesAllRegions). In the Secrets Manager console, retrieve the password from the secret identified by `MasterSecretArn` in the Aurora stack outputs. Enter it at the `psql` prompt.

```bash
export AURORA_HOST='writer-endpoint-from-the-stack'
export RDS_CA_BUNDLE="$HOME/Downloads/global-bundle.pem"
export BOOKSTORE_PG="host=$AURORA_HOST hostaddr=127.0.0.1 port=15432 dbname=bookstore user=bookstore_admin sslmode=verify-full sslrootcert=$RDS_CA_BUNDLE connect_timeout=30"
psql "$BOOKSTORE_PG" -W -c 'SELECT current_database(), ssl FROM pg_stat_ssl WHERE pid = pg_backend_pid();'
```

`hostaddr` sends the connection through the local tunnel. `host` supplies Aurora's DNS name for certificate verification.

## Verify the schema and prepare the app

After connecting, check the schema objects:

```sql
SELECT tablename FROM pg_tables WHERE schemaname = 'bob_book_store_dbo' ORDER BY tablename;
SELECT routine_name FROM information_schema.routines
WHERE routine_schema = 'bob_book_store_dbo' AND routine_type = 'PROCEDURE'
ORDER BY routine_name;
```

The converted SQL creates 11 persistent tables and five procedures. To copy SQL Server application rows into an empty target, use [import-sqlserver-data.sql](../../db-scripts/aurora-postgres/import-sqlserver-data.sql) with a consistent source snapshot. The input is a JSON object keyed by lowercase table names, with an array of rows per table. Use lowercase column names and encode SQL Server `bit` and `rowversion` values as integers. Pass the JSON object as one quoted CSV field on standard input, as described in the script. The import loads tables in foreign-key order, preserves IDs, and advances the identity and rowversion sequences in the same transaction. It excludes SQL Server's EF migration history.

Before switching the .NET 10 app to PostgreSQL, create a separate app login with the privileges it needs and store its credential separately. Keep the administrative secret for provisioning and DDL.

Delete the Aurora stack before removing the Classic VPC. CloudFormation takes a final cluster snapshot on normal stack deletion. Remove that snapshot when you no longer need it.
