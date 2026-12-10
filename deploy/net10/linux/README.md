# .NET 10 on Linux with Classic SQL Server

This deployment publishes the existing `app-net10` project as a self-contained Linux x64 build. CloudFormation creates an Amazon Linux 2023 EC2 instance in the Classic stack's private application subnet. Kestrel listens on port `8081` over loopback. Session Manager provides access from your laptop.

The Linux app uses the existing `BookStoreClassic` SQL Server database. The stack creates a dedicated password in Secrets Manager and configures a SQL login with database read, write, and bookstore procedure permissions. SQL traffic uses TCP `1433` between the Linux app security group and the Windows host security group. The Windows firewall also limits the port to the Linux instance's private IP. SqlClient encrypts the connection and pins the SQL Server certificate.

## Deploy

You need a healthy [Classic stack](../../classic/README.md), the .NET 10 SDK, Python 3.11 or later, and an authenticated AWS CLI profile. The Classic Windows host needs its SSM agent online and the AWSPowerShell module installed. Initial SQL listener setup can briefly interrupt Classic and existing SQL sessions while SQL Server restarts.

From the repository root:

```bash
bash deploy/net10/linux/publish.sh /tmp/bookstore-net10-linux.tar.gz
bash deploy/net10/linux/deploy.sh <aws-profile> <aws-account-id> us-east-2 /tmp/bookstore-net10-linux.tar.gz
```

The deployment discovers its subnet, security group, and Windows host from CloudFormation. Optional fifth and sixth arguments override the Classic and Linux stack names. The installer checks the artifact SHA-256 before extracting it. Stack creation waits for a successful catalog request that reads the seeded SQL Server database.

## Open the app

Use the Linux stack's `InstanceId` output.

```bash
aws ssm start-session --profile <aws-profile> --region us-east-2 \
  --target <linux-instance-id> \
  --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["8081"],"localPortNumber":["8082"]}'
```

Open `http://localhost:8082/Search`. The distinct local port lets you keep an existing Windows app tunnel on `8081`.

Deleting the Linux stack removes the Linux host and the AWS security group rule. Windows-side changes are made by the SSM setup script. To retire the deployment, also remove its Windows firewall rule, dedicated SQL login, and database user. If no workloads still need the private listener, disable that address binding during a maintenance window.
