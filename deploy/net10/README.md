# ASP.NET Core on the Classic bookstore host

Deploy this companion stack to run the transformed ASP.NET Core MVC app on port `8081` alongside Classic on port `8080`. Both IIS sites use the same local `SQLEXPRESS` instance and `BookStoreClassic` database. The new site has its own Windows app pool identity and loopback bindings. The stack leaves the VPC, ingress rules, Classic site configuration, SQL Server network settings, and database schema in place. The first Hosting Bundle installation restarts IIS, briefly interrupting Classic.

## App configuration

The deployed Classic app uses `C:\inetpub\BookstoreClassic\Web.config`. The .NET 10 installer publishes `app-net10/Bookstore.Web/Bookstore.Web.csproj` and sets `ConnectionStrings__BookstoreDatabaseConnection` and `Database__InitializeOnStartup=false` in the published site's IIS `web.config`. The connection uses Windows Integrated Authentication over local shared memory. The Classic stack creates and seeds the database. The laptop tunnel and reader login are for manual inspection.

Use sample data because edits to inventory, orders, and offers appear in both apps. Each site has its own local content directory. Validate the file upload workflow and cross-site image rendering before demoing uploads.

## Deploy

Check that the [Classic stack](../classic/README.md) is healthy and that its database contains all five stored procedures. Build from the full repo checkout with the .NET 10 SDK, Python 3, and AWS CLI available. Use an SSM-managed Windows host from Classic with SSM Agent support for environment variable interpolation.

```bash
bash deploy/net10/publish.sh /tmp/bookstore-net10.zip
bash deploy/net10/deploy.sh "$AWS_PROFILE" "$AWS_ACCOUNT_ID" "$AWS_REGION" \
  /tmp/bookstore-net10.zip
```

The scripts publish the Windows x64 app, create a [private artifact bucket](artifact-bucket.yaml), and deploy the [companion template](bookstore-net10.yaml). The host gets permission to read one artifact, and the installer verifies its SHA-256 before extracting it. The deploy script accepts the Classic and companion stack names as optional fifth and sixth arguments.

Use the `AssociationId` output to check the Systems Manager execution. `Success` means both sites served the seeded catalog. On failure, check the execution output and `C:\BookstoreNet10Setup\install.log`.

Open a second Session Manager tunnel for the new site using the same `InstanceId`. In this example, set `AWS_PROFILE`, `AWS_REGION`, and `INSTANCE_ID` to your deployment's values before running the command.

```bash
aws ssm start-session --profile "$AWS_PROFILE" --region "$AWS_REGION" \
  --target "$INSTANCE_ID" --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["8081"],"localPortNumber":["8081"]}'
```

Open `http://localhost:8081`. Keep the existing `8080` tunnel for Classic. Run the [five UI checks](../../README.md#database-procedures) against the new site before tagging the checkpoint. The installer checks catalog access. The remaining workflows, including writes and file uploads, need validation against the transformed app.

Deleting the companion stack removes the Systems Manager document, association, and artifact read policy. To retire the .NET 10 site while retaining Classic, remove the `BookstoreNet10` IIS site and app pool and revoke its dedicated SQL login and database user. The Classic stack owns the host and shared database. To remove the artifact stack, first empty its bucket.

Regenerate the standalone template after changing the installer.

```bash
python3 deploy/net10/render-template.py > deploy/net10/bookstore-net10.yaml
```
