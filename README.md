# Bob's Used Books Classic

## Overview
Bob's Used Books Classic is a backport of the [Bob's Used Books Sample Application](https://github.com/aws-samples/bobs-used-bookstore-sample). Bob's Used Books Classic is an ASP.NET MVC application that targets .NET Framework 4.8.

## Deploy the SQL Server migration baseline

The CloudFormation stack creates a dedicated VPC and a private Windows EC2 instance. It installs IIS and SQL Server Express, seeds the sample database, and runs smoke checks. The instance has no public IP or inbound security group rules.

1. In the destination AWS account and Region, create a stack from [bookstore-classic.yaml](deploy/classic/bookstore-classic.yaml). The [deployment guide](deploy/classic/README.md#deploy) also includes a CLI workflow.
2. Set `SourceRepository` to the public GitHub repository containing this version, in `OWNER/REPOSITORY` format. Set `SourceCommit` to `1f3655455c13af325b81fd4daae2640ddd23310f`, the pinned revision that introduced the five SQL Server procedures. The template defaults deploy the original Classic sample.
3. Once the stack is ready, confirm that the Systems Manager association succeeded for the instance. Use the `InstanceId` stack output to [start a Session Manager tunnel](deploy/classic/README.md#open-the-bookstore), then open `http://localhost:8080`.

The [editable draw.io architecture diagram](deploy/classic/bookstore-architecture.drawio) shows the VPC layout and access path. Follow the [cleanup instructions](deploy/classic/README.md#remove-the-demo) when you finish.

Use the [Windows workstation stack](deploy/workstation/README.md) to add a private Visual Studio development machine in the same VPC.

## Step 1: Run the .NET 10 app against SQL Server

Make Classic demo changes in `app/` on `main`. Keep the AWS Transform result in `app-net10/` on `transform/net10` alongside the Classic source used for that conversion. Publish `app-net10/Bookstore.Web/Bookstore.Web.csproj` from the full checkout because the data project embeds a SQL script from `db-scripts/`.

For each new conversion, record the Classic commit SHA you submit to AWS Transform. Commit the generated result separately from deployment or compatibility fixes, then tag the revision after verifying both sites. This gives every demo version an exact Classic input and a deployable .NET 10 commit.

The [Linux CloudFormation deployment](deploy/net10/linux/README.md) runs the .NET 10 site on a private Amazon Linux 2023 instance on port `8081`. Classic runs on Windows on port `8080`. Both use the same `BookStoreClassic` SQL Server database, schema, and stored procedures. The [Windows IIS deployment](deploy/net10/README.md) is also available.

## Step 2: Prepare Aurora PostgreSQL

The [Aurora PostgreSQL companion stack](deploy/aurora/README.md) provisions a private `bookstore` database and applies the AWS Transform schema. The deployment guide shows how to open a TLS-verified Session Manager tunnel and check the schema before deploying the PostgreSQL version of the .NET 10 app.

## Step 3: Run the .NET 10 app against Aurora

The [Kiro-converted app](app-net10-aurora/README.md) uses EF Core and Npgsql. Its [Linux CloudFormation deployment](deploy/net10/aurora/README.md) runs on a separate private EC2 instance and uses a dedicated Aurora login with TLS certificate verification. The [Draw.io architecture](deploy/net10/bookstore-architecture.drawio) shows both database paths.

## Prerequisites
To run and debug the application locally you need the following:
* A Windows-based development environment
* The [.NET Framework 4.8 Developer Pack](https://dotnet.microsoft.com/en-us/download/dotnet-framework/thank-you/net48-developer-pack-offline-installer)
* A modern IDE, for example [Visual Studio 2022](https://visualstudio.microsoft.com/vs/) or [JetBrains Rider](https://www.jetbrains.com/rider/)

The original AWS CDK deployment has its own prerequisites:
* An AWS IAM User with an attached _AdministratorAccess_ policy
* The [AWS Cloud Development Kit (CDK)](https://docs.aws.amazon.com/cdk/v2/guide/getting_started.html)
* [Bootstrap](https://docs.aws.amazon.com/cdk/v2/guide/bootstrapping.html) your AWS environment for the AWS CDK by executing `cdk bootstrap` in a terminal window
* [Docker Desktop for Windows](https://docs.docker.com/desktop/install/windows-install/) running Windows containers

## Getting started
Clone the repository or download the source code and open the solution in your preferred IDE. Set _Bookstore.Web_ as the startup project then press **F5** to debug the application.

By default, Bob's Used Books Classic is completely disconnected from AWS. When you are ready you can configure the application to use AWS services by deploying the **BobsUsedBooksClassicCore** CDK stack and updating the service setting in the application's `web.config` file. The application service settings are found within the `<appSettings>` section and are prefixed with "Services/":

```
<appSettings>
    ...
    <add key="Services/Authentication" value="local" />
    <add key="Services/Database" value="local" />
    <add key="Services/FileService" value="local" />
    <add key="Services/ImageValidationService" value="local" />
    <add key="Services/LoggingService" value="local" />
    ...
</appSettings>
```
Change the value of a service from "local" to "aws" to use the AWS implementation of that service.

With the exception of the database service*, you can use any combination of AWS services you like from within your development environment.

> \* The RDS for SQL Server database is deployed to a private subnet and is not accessible outside of the application's VPC

## Database procedures

The CloudFormation installer and the local EF initializer install the procedures automatically when they set up a fresh database. For a manual upgrade, run the [stored-procedure migration](db-scripts/bookstore-procedures.sql) in the configured bookstore database before starting the updated app. Use a database administrator account and a client that supports `GO` batch separators, such as SSMS or `sqlcmd`. The script is safe to rerun. Add the application database user to the `bookstore_procedure_user` role and retain its existing table permissions.

| UI workflow | SQL Server procedure | What to try |
| --- | --- | --- |
| Storefront **Search** | `dbo.SearchBooks` | Search by title, author, or reference, then change the sort or page. The procedure uses `sp_executesql` with an allowlisted sort and returns a total match count. |
| **Admin → Dashboard** | `dbo.GetAdminDashboard` | Open the dashboard to see summary counts and top books by units ordered. The procedure returns two result sets. |
| **Admin → Offers** | `dbo.UpdateOfferStatus` | Approve or reject an offer, confirm shipment, or mark it paid. The procedure checks the offer's `rowversion` and uses `OUTPUT INTO` to record the status change. |
| **Admin → Inventory → Adjust Stock** | `dbo.AdjustInventoryBatch` | Enter one book ID and signed stock change per line, such as `4, -2`. A table-valued parameter carries the batch, and either every adjustment succeeds or none does. |
| **Cart → Checkout** | `dbo.PlaceOrderFromCart` | Sign in, select an active delivery address, and click **Finish your order**. A transaction creates the order, deducts stock, and removes the purchased items from the cart. |

Checkout leaves wishlist items and completely out-of-stock books in the cart. If a book has some stock but the cart requests more than is available, checkout rolls back and asks the customer to review the quantities.

## Amazon Cognito first run
Use the following credentials the first time you authenticate using the AWS implementation of the authentication service:

* Username: **Admin**
* Password: **P@ssword1**

## Original CDK deployment

Bob's Used Books Classic includes a CDK stack called **BobsUsedBooksClassicECS** that automatically containerizes the application and deploys it to Amazon ECS on Fargate. You need to have Docker Desktop configured to use Windows containers before deploying the CDK stack. To deploy the application, open a terminal window and execute the following command:
```
cdk deploy BobsUsedBooksClassicECS
```
When the application is deployed to ECS on Fargate it is automatically configured to integrate with all supported AWS services except for Amazon Cognito. The Amazon Cognito Hosted UI requires login redirects to use HTTPS (except for http://localhost). ECS on Fargate is configured to use HTTP which means the application has to use the local authentication service.

## Deleting the CDK resources

When you have completed working with the sample applications we recommend deleting the resources to avoid possible charges. To do this, either:

* Navigate to the CloudFormation dashboard in the AWS Management Console and delete all **BobsUsedBooksClassic** stacks, or

* In a terminal window navigate to the solution folder and run the command `cdk destroy BobsUsedBooksClassic*`.
