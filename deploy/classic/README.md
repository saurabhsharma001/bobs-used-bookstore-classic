# Classic bookstore on private Windows EC2

This stack creates a dedicated VPC, a private Windows Server 2022 EC2 instance, encrypted gp3 storage, a NAT gateway for HTTPS egress, and a Systems Manager association that installs IIS and local SQL Server 2022 Express. It publishes the pinned source revision selected in the stack and seeds `BookStoreClassic` from that revision. The same VPC uses one Availability Zone for this disposable migration baseline. The host has no public IP and its security group has zero inbound rules. TCP 443 egress is open to all IPv4 destinations for Systems Manager, Microsoft installers, the source archive, and NuGet. SQL Server uses local shared memory and Windows authentication. The installer applies and verifies SQL Server security update KB5136059 when the installed build is older. The IIS app pool gets database read/write permissions and no database administration permissions.

Open [bookstore-architecture.drawio](bookstore-architecture.drawio) in draw.io to view or edit the network layout and Session Manager access path.

## Deploy

For a one-file deployment, upload `bookstore-classic.yaml` in the CloudFormation console in the destination account. Choose a Region, enter a stack name, set `InstallMicrosoftIntermediate` to `true` if you approve the checksum-pinned Microsoft certificate import, and acknowledge IAM resource creation. The stack provisions its own VPC and runs the installer and smoke checks automatically. Use the stack's `AssociationId` output to check the installation result and `InstanceId` to connect.

Use AWS CLI v2, Python 3, and an AWS CLI profile with temporary credentials for the destination account. The deployer needs permission to create the stack's EC2, VPC, IAM and Systems Manager resources. Inventory existing or connected network ranges before reserving `10.172.0.0/24`.

```bash
./deploy/classic/deploy.sh <profile> <account-id> <region> [stack-name]
```

The template defaults to the original Classic baseline. To deploy the [stored-procedure version](../../README.md#database-procedures), set `SourceRepository` to the public GitHub repository in `OWNER/REPOSITORY` format and `SourceCommit` to the full SHA of the desired revision. With the CLI helper, supply `BOOKSTORE_SOURCE_REPOSITORY` and `BOOKSTORE_SOURCE_COMMIT` together.

```bash
BOOKSTORE_SOURCE_REPOSITORY='OWNER/REPOSITORY' \
BOOKSTORE_SOURCE_COMMIT='1f3655455c13af325b81fd4daae2640ddd23310f' \
./deploy/classic/deploy.sh <profile> <account-id> <region> [stack-name]
```

The installer applies `db-scripts/bookstore-procedures.sql` when present in the selected source and grants the app the procedure role. A reinstall on the same instance preserves its database and data.

For a local source snapshot already staged on the Windows host, an administrator can run `install.ps1 -SourcePath <absolute-source-directory>`. The standalone script has no embedded smoke checks. The CloudFormation version runs the smoke checks automatically.

After editing the infrastructure or PowerShell sources, regenerate the standalone template from the repository root.

```bash
python3 deploy/classic/render-template.py > deploy/classic/bookstore-classic.yaml
```

The helper verifies the account, renders the CloudFormation template with the PowerShell embedded, and deploys it. It stages no artifacts in your account. Microsoft installers and NuGet dependencies are downloaded by the Windows host. Visual Studio Build Tools needs Microsoft Windows Code Signing PCA 2024. If it is missing from the Windows intermediate CA store, review `InstallMicrosoftIntermediate` before enabling it. With `BOOKSTORE_INSTALL_MS_INTERMEDIATE=true` prefixed to the deploy command, the installer imports that specific Microsoft intermediate after verifying its pinned SHA-256. The installer uses the Microsoft root already trusted by Windows. A change to either PowerShell file creates a new version of the install document as a new CloudFormation resource. The association runs the installer on the private host. CloudFormation completion means the infrastructure is ready and the association has been created. The helper waits for the installation and smoke checks on the specific instance.

```bash
aws ssm describe-association-executions \
  --profile <profile> --region <region> --association-id <AssociationId>
```

Check the instance target status with `describe-association-execution-targets`. A `Success` status for the `InstanceId` confirms that the loopback catalog request found the sample data, demo authentication reached the administration page, and the authenticated request wrote its customer record to SQL Server. On failure, inspect the association execution target and `C:\BookstoreSetup\install.log` through Systems Manager. The installer can be reapplied with `aws ssm start-associations-once --association-ids <AssociationId>` in the same account and Region.

The sample build verifies NuGet package signatures and uses locally cached certificate revocation information during restore. This avoids waiting for HTTP revocation endpoints from the HTTPS-only subnet. Build diagnostics are in `C:\BookstoreSetup\msbuild.log`.

The default Windows AMI parameter tracks the latest AWS Windows Server 2022 base image in the destination Region. If that image changes, a stack update can replace the EC2 instance and its local SQL Server database. Export any data you need before updating an existing demo.

## Open the bookstore

Install the Session Manager plugin for the AWS CLI and use an authorized role scoped to the instance. Start the tunnel with the `InstanceId` stack output.

```bash
aws ssm start-session --profile <profile> --region <region> \
  --target <InstanceId> --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["8080"],"localPortNumber":["8080"]}'
```

Open `http://localhost:8080`. Use `localhost` in the browser so the HTTP Host header works with either loopback address on the Windows host. This sample's local sign-in grants an administrator role, and NuGet reports vulnerabilities in the original `Magick.NET-Q8-AnyCPU` dependency. Use this stack for a single authorized operator and sample data. Upload only trusted sample files.

## Remove the demo

The EC2 instance, EBS volume, NAT gateway, and public IPv4 address incur charges. The NAT gateway continues to incur charges if EC2 is stopped. To remove the demo and its local SQL Server data, delete the CloudFormation stack in the Region where you deployed it. Export any migration artifacts you want to keep before deletion.
