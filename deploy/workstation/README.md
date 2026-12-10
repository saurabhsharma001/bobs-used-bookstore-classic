# Windows development workstation

This stack adds a Windows Server 2022 desktop to the Classic stack's private subnet. It uses the existing NAT gateway for outbound HTTPS. The default `m7i.xlarge` has 4 vCPUs and 16 GiB RAM, with a 120 GiB encrypted gp3 disk. The instance requires IMDSv2, has no public IP, and accepts Remote Desktop through Systems Manager without inbound security group rules.

During deployment, Systems Manager verifies the SHA-256 of the bundled public Microsoft Windows Code Signing PCA 2024 certificate and installs it in the Windows intermediate CA store. This fixes the Visual Studio 2026 bootstrapper's `0x80096004` signing error on a fresh workstation. CloudFormation waits for the association to succeed. You can find its status in Systems Manager State Manager using the `SigningCertificateAssociationId` stack output.

## Deploy

Set the AWS profile and Region for the account where you already deployed [the Classic stack](../classic/README.md). Run from the repository root with AWS CLI v2.

```sh
export AWS_PROFILE='your-profile'
export AWS_DEFAULT_REGION=us-east-2
classic_stack=bookstore-classic
workstation_stack=bookstore-dev

aws sts get-caller-identity

vpc_id=$(aws cloudformation describe-stack-resource \
  --stack-name "${classic_stack:?Set classic_stack to the existing Classic stack name}" \
  --logical-resource-id Vpc \
  --query 'StackResourceDetail.PhysicalResourceId' --output text)
subnet_id=$(aws cloudformation describe-stack-resource \
  --stack-name "${classic_stack:?Set classic_stack to the existing Classic stack name}" \
  --logical-resource-id ApplicationSubnet \
  --query 'StackResourceDetail.PhysicalResourceId' --output text)

aws cloudformation deploy \
  --stack-name "$workstation_stack" \
  --template-file deploy/workstation/bookstore-workstation.yaml \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides VpcId="$vpc_id" SubnetId="$subnet_id"
```

If the subnet's Availability Zone has no `m7i.xlarge` capacity, add `InstanceType=<available-x86-instance-type>` to the parameter overrides. You can also deploy the template into another VPC by supplying that VPC and one of its private subnets with outbound HTTPS.

## Open the Windows desktop

1. In the same AWS account and Region, open CloudFormation and find the workstation stack's `InstanceId` and `WindowsPrivateKeyParameter` outputs. Allow a few minutes for Windows to generate the initial password and for the node to appear online in Systems Manager.
2. Download the generated RSA key to a temporary file. Use the `WindowsPrivateKeyParameter` value as the parameter name. Access to this parameter should be limited to authorized workstation operators.

   ```sh
   export AWS_PROFILE='your-profile'
   export AWS_DEFAULT_REGION=us-east-2
   workstation_stack=bookstore-dev

   key_parameter=$(aws cloudformation describe-stacks --stack-name "$workstation_stack" \
     --query 'Stacks[0].Outputs[?OutputKey==`WindowsPrivateKeyParameter`].OutputValue | [0]' \
     --output text) &&
   key_file=$(mktemp /tmp/bookstore-rdp.XXXXXXXX) &&
   aws ssm get-parameter --name "$key_parameter" --with-decryption \
     --query 'Parameter.Value' --output text > "$key_file" &&
   printf 'PEM file: %s\n' "$key_file"
   ```

3. Open **Systems Manager → Fleet Manager**. Select the instance and choose **Node actions → Connect with Remote Desktop**. Choose **Key pair → Browse local machine** and select the PEM file. Delete the temporary file after connecting with `rm -f "$key_file"`.

For the [Session Manager port-forwarding workflow](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-sessions-start.html), install the Session Manager plugin on your Mac. Use **EC2 → Instances → Connect → RDP client → Get password** with the PEM file, then delete the file. Start the following tunnel and point Windows App on your Mac at `127.0.0.1:13389`. Sign in with `Administrator` and the decrypted Windows password.

```sh
instance_id=$(aws cloudformation describe-stacks --stack-name "$workstation_stack" \
  --query 'Stacks[0].Outputs[?OutputKey==`InstanceId`].OutputValue | [0]' \
  --output text)
aws ssm start-session --target "$instance_id" \
  --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["3389"],"localPortNumber":["13389"]}'
```

## Load the bookstore in Visual Studio

1. Inside the workstation, install [Visual Studio 2026](https://visualstudio.microsoft.com/downloads/) with **ASP.NET and web development**. Include the .NET 10 SDK for the transformed app. Include the .NET Framework 4.8 targeting pack and project templates if you also want to open Classic.
2. Clone your demo repository with Visual Studio's **Clone a repository** option or Git. Open `BobsBookstoreClassic.sln` for Classic. For the transformed app, check out the branch containing the AWS Transform output and open `app-net10/Bookstore.Web/Bookstore.Web.csproj` as the startup project. Transfer a local-only checkout to the workstation if you have yet to publish that branch.
3. To debug with a database, use a development SQL Server database. Classic reads `BookstoreDatabaseConnection` from `app/Bookstore.Web/Web.config`. The transformed app reads it from `app-net10/Bookstore.Web/appsettings.json` under `ConnectionStrings`. For the transformed app you can also set the `ConnectionStrings__BookstoreDatabaseConnection` environment variable for the debug process to keep credentials out of the repository.

The workstation allows outbound TCP 443. If a dependency fails to download or verify, consult [Microsoft's Visual Studio network endpoint requirements](https://learn.microsoft.com/en-us/visualstudio/install/install-and-use-visual-studio-behind-a-firewall-or-proxy-server).

Stop the instance when you finish a development session to avoid ongoing EC2 compute charges. The EBS disk stays attached and billable. Before deleting the workstation stack, save any unpushed changes and anything you need from the disk. Delete the workstation stack before deleting the Classic stack that owns its subnet.
