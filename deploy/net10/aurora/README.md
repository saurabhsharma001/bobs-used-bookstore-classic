# .NET 10 on Linux with Aurora PostgreSQL
This deployment publishes `app-net10-aurora` as a self-contained Linux x64 build and runs it on an Amazon Linux 2023 EC2 instance in the Classic stack's private application subnet. Kestrel listens on port `8081` over loopback. Session Manager provides access from your laptop. The app uses the existing `bookstore` database of the [Aurora stack](../../aurora/README.md) and does not use SQL Server.

The stack creates its own security group, the Aurora ingress rule for it, a generated password in Secrets Manager, and a Lambda custom resource. The Lambda connects through the RDS Data API with the Aurora admin secret and creates a dedicated login, `bookstore_app`. The login has `SELECT`, `INSERT`, `UPDATE`, and `DELETE` on the `bob_book_store_dbo` tables, sequence access, and `EXECUTE` on the five procedures. It cannot create or alter objects. The app connects over TLS with `SSL Mode=VerifyFull` against the Amazon RDS global CA bundle.

The Aurora and Classic stacks are not changed. The new stack adds one ingress rule (TCP 5432 from its app security group) to the Aurora security group.

## Deploy
You need healthy Classic and Aurora stacks, the .NET 10 SDK, Python 3.11 or later, and an authenticated AWS CLI profile. The Aurora cluster must have the converted schema and the data you want the app to show.

From the repository root:
```bash
bash deploy/net10/aurora/publish.sh /tmp/bookstore-net10-aurora.tar.gz
bash deploy/net10/aurora/deploy.sh <aws-profile> <aws-account-id> us-east-2 /tmp/bookstore-net10-aurora.tar.gz
```
The deploy script discovers the VPC, subnet, Aurora endpoint, cluster ARN, security group, and admin secret from CloudFormation. Optional fifth to seventh arguments override the Classic, Aurora, and app stack names. The installer checks the artifact SHA-256 before extracting it. Stack creation waits for a catalog request that reads the Aurora database. If Aurora has auto-paused, the first connection can take about 15 seconds.

Regenerate the standalone template after changing `database-setup.py` or `install-app.sh`. The deploy script does this itself.
```bash
python3 deploy/net10/aurora/render-template.py > /tmp/bookstore-net10-aurora.yaml
```

## Open the app
Use the stack's `InstanceId` output.
```bash
aws ssm start-session --profile <aws-profile> --region us-east-2 \
  --target <instance-id> --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["8081"],"localPortNumber":["8083"]}'
```
Open `http://localhost:8083/Search`. Port `8083` leaves `8081` and `8082` free for the Windows and SQL Server Linux tunnels.

## Remove
Deleting the stack removes the Linux host, its security group, the Aurora ingress rule, and the app login secret. Its Lambda drops the `bookstore_app` role on delete. The Aurora cluster and its data are untouched. To remove the artifact stack, first empty its bucket.
