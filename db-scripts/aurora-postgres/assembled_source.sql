-- === pass0_batch0_source.sql ===


-- === pass1_batch0_source.sql ===
SET QUOTED_IDENTIFIER ON
GO

CREATE TABLE [dbo].[__MigrationHistory](
	[MigrationId] [nvarchar](150) NOT NULL,
	[ContextKey] [nvarchar](300) NOT NULL,
	[Model] [varbinary](max) NOT NULL,
	[ProductVersion] [nvarchar](32) NOT NULL,
 CONSTRAINT [PK_dbo.__MigrationHistory] PRIMARY KEY CLUSTERED
(
	[MigrationId] ASC,
	[ContextKey] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[Address](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[AddressLine1] [nvarchar](max) NULL,
	[AddressLine2] [nvarchar](max) NULL,
	[City] [nvarchar](max) NULL,
	[State] [nvarchar](max) NULL,
	[Country] [nvarchar](max) NULL,
	[ZipCode] [nvarchar](max) NULL,
	[CustomerId] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.Address] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[Book](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[Name] [nvarchar](max) NULL,
	[Author] [nvarchar](max) NULL,
	[Year] [int] NULL,
	[ISBN] [nvarchar](max) NULL,
	[PublisherId] [int] NOT NULL,
	[BookTypeId] [int] NOT NULL,
	[GenreId] [int] NOT NULL,
	[ConditionId] [int] NOT NULL,
	[CoverImageUrl] [nvarchar](max) NULL,
	[Summary] [nvarchar](max) NULL,
	[Price] [decimal](18, 2) NOT NULL,
	[Quantity] [int] NOT NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.Book] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[Customer](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[Sub] [nvarchar](450) NULL,
	[Username] [nvarchar](max) NULL,
	[FirstName] [nvarchar](max) NULL,
	[LastName] [nvarchar](max) NULL,
	[Email] [nvarchar](max) NULL,
	[DateOfBirth] [datetime] NULL,
	[Phone] [nvarchar](max) NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.Customer] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[Offer](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[Author] [nvarchar](max) NULL,
	[ISBN] [nvarchar](max) NULL,
	[BookName] [nvarchar](max) NULL,
	[FrontUrl] [nvarchar](max) NULL,
	[GenreId] [int] NOT NULL,
	[ConditionId] [int] NOT NULL,
	[PublisherId] [int] NOT NULL,
	[BookTypeId] [int] NOT NULL,
	[Summary] [nvarchar](max) NULL,
	[OfferStatus] [int] NOT NULL,
	[Comment] [nvarchar](max) NULL,
	[CustomerId] [int] NOT NULL,
	[BookPrice] [decimal](18, 2) NOT NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.Offer] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[Order](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[CustomerId] [int] NOT NULL,
	[AddressId] [int] NOT NULL,
	[DeliveryDate] [datetime] NOT NULL,
	[OrderStatus] [int] NOT NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.Order] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[OrderItem](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[OrderId] [int] NOT NULL,
	[BookId] [int] NOT NULL,
	[Quantity] [int] NOT NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.OrderItem] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[ReferenceData](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[DataType] [int] NOT NULL,
	[Text] [nvarchar](max) NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.ReferenceData] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[ShoppingCart](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[CorrelationId] [nvarchar](max) NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.ShoppingCart] PRIMARY KEY CLUSTERED
(
	[Id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

CREATE TABLE [dbo].[ShoppingCartItem](
	[Id] [int] IDENTITY(1,1) NOT NULL,
	[ShoppingCartId] [int] NOT NULL,
	[BookId] [int] NOT NULL,
	[Quantity] [int] NOT NULL,
	[WantToBuy] [bit] NOT NULL,
	[CreatedBy] [nvarchar](max) NULL,
	[CreatedOn] [datetime] NOT NULL,
	[UpdatedOn] [datetime] NOT NULL,
	[RowVersion] [timestamp] NOT NULL,
 CONSTRAINT [PK_dbo.ShoppingCartItem] PRIMARY KEY CLUSTERED
(
	[Id] ASC,
	[ShoppingCartId] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
GO

IF TYPE_ID(N'dbo.InventoryAdjustment') IS NULL
    EXEC(N'CREATE TYPE dbo.InventoryAdjustment AS TABLE (BookId int NOT NULL PRIMARY KEY, Delta int NOT NULL)');

IF OBJECT_ID(N'dbo.OfferStatusHistory', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.OfferStatusHistory (
        Id int IDENTITY PRIMARY KEY,OfferId int NOT NULL,
        PreviousStatus int NOT NULL,
        NewStatus int NOT NULL,
        ChangedBy nvarchar(450) NOT NULL,
        ChangedOn datetime2(3) NOT NULL
    );
END;
GO
CREATE TABLE #Matches (Id int NOT NULL PRIMARY KEY);
GO


-- === pass2_batch0_source.sql ===
SET QUOTED_IDENTIFIER ON
GO

ALTER TABLE [dbo].[Address]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Address_dbo.Customer_CustomerId] FOREIGN KEY([CustomerId])
REFERENCES [dbo].[Customer] ([Id])
ON DELETE CASCADE
GO

ALTER TABLE [dbo].[Address] CHECK CONSTRAINT [FK_dbo.Address_dbo.Customer_CustomerId]
GO

ALTER TABLE [dbo].[Book]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_BookTypeId] FOREIGN KEY([BookTypeId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Book] CHECK CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_BookTypeId]
GO

ALTER TABLE [dbo].[Book]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_ConditionId] FOREIGN KEY([ConditionId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Book] CHECK CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_ConditionId]
GO

ALTER TABLE [dbo].[Book]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_GenreId] FOREIGN KEY([GenreId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Book] CHECK CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_GenreId]
GO

ALTER TABLE [dbo].[Book]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_PublisherId] FOREIGN KEY([PublisherId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Book] CHECK CONSTRAINT [FK_dbo.Book_dbo.ReferenceData_PublisherId]
GO

ALTER TABLE [dbo].[Offer]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Offer_dbo.Customer_CustomerId] FOREIGN KEY([CustomerId])
REFERENCES [dbo].[Customer] ([Id])
ON DELETE CASCADE
GO

ALTER TABLE [dbo].[Offer] CHECK CONSTRAINT [FK_dbo.Offer_dbo.Customer_CustomerId]
GO

ALTER TABLE [dbo].[Offer]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_BookTypeId] FOREIGN KEY([BookTypeId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Offer] CHECK CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_BookTypeId]
GO

ALTER TABLE [dbo].[Offer]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_ConditionId] FOREIGN KEY([ConditionId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Offer] CHECK CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_ConditionId]
GO

ALTER TABLE [dbo].[Offer]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_GenreId] FOREIGN KEY([GenreId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Offer] CHECK CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_GenreId]
GO

ALTER TABLE [dbo].[Offer]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_PublisherId] FOREIGN KEY([PublisherId])
REFERENCES [dbo].[ReferenceData] ([Id])
GO

ALTER TABLE [dbo].[Offer] CHECK CONSTRAINT [FK_dbo.Offer_dbo.ReferenceData_PublisherId]
GO

ALTER TABLE [dbo].[Order]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Order_dbo.Address_AddressId] FOREIGN KEY([AddressId])
REFERENCES [dbo].[Address] ([Id])
ON DELETE CASCADE
GO

ALTER TABLE [dbo].[Order] CHECK CONSTRAINT [FK_dbo.Order_dbo.Address_AddressId]
GO

ALTER TABLE [dbo].[Order]  WITH CHECK ADD  CONSTRAINT [FK_dbo.Order_dbo.Customer_CustomerId] FOREIGN KEY([CustomerId])
REFERENCES [dbo].[Customer] ([Id])
GO

ALTER TABLE [dbo].[Order] CHECK CONSTRAINT [FK_dbo.Order_dbo.Customer_CustomerId]
GO

ALTER TABLE [dbo].[OrderItem]  WITH CHECK ADD  CONSTRAINT [FK_dbo.OrderItem_dbo.Book_BookId] FOREIGN KEY([BookId])
REFERENCES [dbo].[Book] ([Id])
ON DELETE CASCADE
GO

ALTER TABLE [dbo].[OrderItem] CHECK CONSTRAINT [FK_dbo.OrderItem_dbo.Book_BookId]
GO

ALTER TABLE [dbo].[OrderItem]  WITH CHECK ADD  CONSTRAINT [FK_dbo.OrderItem_dbo.Order_OrderId] FOREIGN KEY([OrderId])
REFERENCES [dbo].[Order] ([Id])
ON DELETE CASCADE
GO

ALTER TABLE [dbo].[OrderItem] CHECK CONSTRAINT [FK_dbo.OrderItem_dbo.Order_OrderId]
GO

ALTER TABLE [dbo].[ShoppingCartItem]  WITH CHECK ADD  CONSTRAINT [FK_dbo.ShoppingCartItem_dbo.Book_BookId] FOREIGN KEY([BookId])
REFERENCES [dbo].[Book] ([Id])
ON DELETE CASCADE
GO

ALTER TABLE [dbo].[ShoppingCartItem] CHECK CONSTRAINT [FK_dbo.ShoppingCartItem_dbo.Book_BookId]
GO

ALTER TABLE [dbo].[ShoppingCartItem]  WITH CHECK ADD  CONSTRAINT [FK_dbo.ShoppingCartItem_dbo.ShoppingCart_ShoppingCartId] FOREIGN KEY([ShoppingCartId])
REFERENCES [dbo].[ShoppingCart] ([Id])
ON DELETE CASCADE
GO

ALTER TABLE [dbo].[ShoppingCartItem] CHECK CONSTRAINT [FK_dbo.ShoppingCartItem_dbo.ShoppingCart_ShoppingCartId]
GO

/****** Object:  Index [IX_CustomerId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_CustomerId] ON [dbo].[Address]
(
	[CustomerId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_BookTypeId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_BookTypeId] ON [dbo].[Book]
(
	[BookTypeId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_ConditionId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_ConditionId] ON [dbo].[Book]
(
	[ConditionId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_GenreId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_GenreId] ON [dbo].[Book]
(
	[GenreId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_PublisherId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_PublisherId] ON [dbo].[Book]
(
	[PublisherId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_Sub]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE UNIQUE NONCLUSTERED INDEX [IX_Sub] ON [dbo].[Customer]
(
	[Sub] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_BookTypeId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_BookTypeId] ON [dbo].[Offer]
(
	[BookTypeId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_ConditionId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_ConditionId] ON [dbo].[Offer]
(
	[ConditionId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_CustomerId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_CustomerId] ON [dbo].[Offer]
(
	[CustomerId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_GenreId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_GenreId] ON [dbo].[Offer]
(
	[GenreId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_PublisherId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_PublisherId] ON [dbo].[Offer]
(
	[PublisherId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_AddressId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_AddressId] ON [dbo].[Order]
(
	[AddressId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_CustomerId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_CustomerId] ON [dbo].[Order]
(
	[CustomerId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_BookId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_BookId] ON [dbo].[OrderItem]
(
	[BookId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_OrderId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_OrderId] ON [dbo].[OrderItem]
(
	[OrderId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_BookId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_BookId] ON [dbo].[ShoppingCartItem]
(
	[BookId] ASC
) ON [PRIMARY]
GO

/****** Object:  Index [IX_ShoppingCartId]    Script Date: 9/12/2024 2:57:51 AM ******/
CREATE NONCLUSTERED INDEX [IX_ShoppingCartId] ON [dbo].[ShoppingCartItem]
(
	[ShoppingCartId] ASC
) ON [PRIMARY]
GO


-- === pass3_batch0_source.sql ===
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE dbo.SearchBooks
    @Search nvarchar(max), @Sort nvarchar(16), @PageIndex int, @PageSize int,
    @TotalCount int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    IF @PageIndex < 1 OR @PageSize < 1 THROW 51000, 'Invalid search page.', 1;

    CREATE TABLE #Matches (Id int NOT NULL PRIMARY KEY);
    INSERT #Matches (Id)
    SELECT b.Id FROM dbo.Book b
    JOIN dbo.ReferenceData g ON g.Id = b.GenreId
    JOIN dbo.ReferenceData t ON t.Id = b.BookTypeId
    JOIN dbo.ReferenceData p ON p.Id = b.PublisherId
    WHERE @Search IS NULL OR CHARINDEX(@Search, b.Name) > 0 OR CHARINDEX(@Search, b.Author) > 0
       OR CHARINDEX(@Search, b.ISBN) > 0 OR CHARINDEX(@Search, g.Text) > 0
       OR CHARINDEX(@Search, t.Text) > 0 OR CHARINDEX(@Search, p.Text) > 0;

    SELECT @TotalCount = COUNT(*) FROM #Matches;
    DECLARE @OrderBy nvarchar(40) = CASE @Sort
        WHEN N'PriceAsc' THEN N'b.Price ASC, b.Id ASC'
        WHEN N'PriceDesc' THEN N'b.Price DESC, b.Id ASC'
        ELSE N'b.Name ASC, b.Id ASC' END;
    DECLARE @Offset bigint = (CONVERT(bigint, @PageIndex) - 1) * @PageSize;
    DECLARE @Sql nvarchar(max) = N'SELECT b.* FROM dbo.Book b JOIN #Matches m ON m.Id = b.Id ORDER BY '
        + @OrderBy + N' OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY';
    EXEC sys.sp_executesql @Sql, N'@Offset bigint, @PageSize int', @Offset, @PageSize;
END;
GO

CREATE OR ALTER PROCEDURE dbo.GetAdminDashboard
    @AsOfUtc datetime2(3), @LowStockThreshold int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MonthStart date = DATEFROMPARTS(YEAR(@AsOfUtc), MONTH(@AsOfUtc), 1);
    SELECT o.PendingOrders, o.PastDueOrders, o.OrdersThisMonth, o.OrdersTotal,
           f.PendingOffers, f.OffersThisMonth, f.OffersTotal,
           b.LowStock, b.OutOfStock, b.StockTotal
    FROM (
        SELECT COUNT(CASE WHEN OrderStatus = 0 THEN 1 END) AS PendingOrders,
               COUNT(CASE WHEN OrderStatus = 1 AND DeliveryDate < @AsOfUtc THEN 1 END) AS PastDueOrders,
               COUNT(CASE WHEN CreatedOn >= @MonthStart THEN 1 END) AS OrdersThisMonth,
               COUNT(*) AS OrdersTotal FROM dbo.[Order]
    ) o CROSS JOIN (
        SELECT COUNT(CASE WHEN OfferStatus = 0 THEN 1 END) AS PendingOffers,
               COUNT(CASE WHEN CreatedOn >= @MonthStart THEN 1 END) AS OffersThisMonth,
               COUNT(*) AS OffersTotal FROM dbo.Offer
    ) f CROSS JOIN (
        SELECT COUNT(CASE WHEN Quantity > 0 AND Quantity < @LowStockThreshold THEN 1 END) AS LowStock,
               COUNT(CASE WHEN Quantity = 0 THEN 1 END) AS OutOfStock,
               COUNT(*) AS StockTotal FROM dbo.Book
    ) b;

    SELECT TOP (5) b.Id AS BookId, b.Name AS BookName, sales.UnitsOrdered
    FROM (
        SELECT i.BookId, SUM(CONVERT(bigint, i.Quantity)) AS UnitsOrdered
        FROM dbo.OrderItem i JOIN dbo.[Order] o ON o.Id = i.OrderId
        WHERE o.OrderStatus <> 4
        GROUP BY i.BookId
    ) sales JOIN dbo.Book b ON b.Id = sales.BookId
    ORDER BY sales.UnitsOrdered DESC, b.Id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.UpdateOfferStatus
    @OfferId int, @ExpectedVersion binary(8), @NewStatus int, @Actor nvarchar(450)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Changes TABLE (OfferId int, PreviousStatus int, NewStatus int);
    DECLARE @Now datetime2(3) = SYSUTCDATETIME();
    IF NULLIF(@Actor, N'') IS NULL THROW 51010, 'Offer changes require an authenticated actor.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Offer SET OfferStatus = @NewStatus, UpdatedOn = @Now
        OUTPUT inserted.Id, deleted.OfferStatus, inserted.OfferStatus INTO @Changes
        WHERE Id = @OfferId AND RowVersion = @ExpectedVersion
          AND ((OfferStatus = 0 AND @NewStatus IN (1, 4))
            OR (OfferStatus = 1 AND @NewStatus = 2)
            OR (OfferStatus = 2 AND @NewStatus = 3));
        IF @@ROWCOUNT <> 1 THROW 51011, 'The offer changed or that status is unavailable. Refresh and try again.', 1;

        INSERT dbo.OfferStatusHistory (OfferId, PreviousStatus, NewStatus, ChangedBy, ChangedOn)
        SELECT OfferId, PreviousStatus, NewStatus, @Actor, @Now FROM @Changes;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.AdjustInventoryBatch @Adjustments dbo.InventoryAdjustment READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Count int = (SELECT COUNT(*) FROM @Adjustments);
    IF @Count NOT BETWEEN 1 AND 100 OR EXISTS (SELECT 1 FROM @Adjustments WHERE Delta = 0 OR BookId <= 0)
        THROW 51012, 'Enter between 1 and 100 books with nonzero adjustments.', 1;

    DECLARE @Changes TABLE (BookId int, PreviousQuantity int, NewQuantity int);
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE b SET Quantity = CONVERT(int, CONVERT(bigint, b.Quantity) + a.Delta), UpdatedOn = SYSUTCDATETIME()
        OUTPUT inserted.Id, deleted.Quantity, inserted.Quantity INTO @Changes
        FROM dbo.Book b JOIN @Adjustments a ON a.BookId = b.Id
        WHERE CONVERT(bigint, b.Quantity) + a.Delta BETWEEN 0 AND 2147483647;
        IF @@ROWCOUNT <> @Count THROW 51013, 'A book was missing or the adjustment would leave its stock outside the valid range. No stock was changed.', 1;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
    SELECT BookId, PreviousQuantity, NewQuantity FROM @Changes ORDER BY BookId;
END;
GO

CREATE OR ALTER PROCEDURE dbo.PlaceOrderFromCart
    @CustomerSub nvarchar(450), @CorrelationId nvarchar(max), @AddressId int, @DeliveryDate datetime,
    @OrderId int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @OrderId = NULL;
    DECLARE @CustomerId int, @CartId int, @Now datetime = GETUTCDATE();
    DECLARE @Items TABLE (Id int PRIMARY KEY, BookId int NOT NULL, Quantity int NOT NULL);
    DECLARE @NewOrder TABLE (Id int NOT NULL);

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @CustomerId = Id FROM dbo.Customer WHERE Sub = @CustomerSub;
        IF NOT EXISTS (SELECT 1 FROM dbo.Address WITH (HOLDLOCK) WHERE Id = @AddressId AND CustomerId = @CustomerId AND IsActive = 1)
            THROW 51014, 'Select an active delivery address from your account.', 1;

        SELECT @CartId = Id FROM dbo.ShoppingCart WHERE CorrelationId = @CorrelationId;
        -- Serialize checkouts of this cart by locking its primary-key row first.
        SELECT @CartId = Id FROM dbo.ShoppingCart WITH (UPDLOCK, HOLDLOCK) WHERE Id = @CartId;
        INSERT @Items (Id, BookId, Quantity)
        SELECT i.Id, i.BookId, i.Quantity
        FROM dbo.ShoppingCartItem i WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.Book b WITH (UPDLOCK, HOLDLOCK) ON b.Id = i.BookId
        WHERE i.ShoppingCartId = @CartId AND i.WantToBuy = 1 AND b.Quantity > 0;

        IF NOT EXISTS (SELECT 1 FROM @Items)
            THROW 51015, 'There are no in-stock items to order. Review your cart.', 1;
        IF EXISTS (SELECT 1 FROM @Items WHERE Quantity <= 0)
            THROW 51016, 'The cart contains an invalid quantity. Review your cart.', 1;

        DECLARE @Required TABLE (BookId int PRIMARY KEY, Quantity bigint NOT NULL);
        INSERT @Required SELECT BookId, SUM(CONVERT(bigint, Quantity)) FROM @Items GROUP BY BookId;
        UPDATE b SET Quantity = CONVERT(int, b.Quantity - r.Quantity), UpdatedOn = @Now
        FROM dbo.Book b JOIN @Required r ON r.BookId = b.Id
        WHERE b.Quantity >= r.Quantity;
        IF @@ROWCOUNT <> (SELECT COUNT(*) FROM @Required)
            THROW 51017, 'There is not enough stock to fill one or more cart lines. Review your quantities.', 1;

        INSERT dbo.[Order] (CustomerId, AddressId, DeliveryDate, OrderStatus, CreatedBy, CreatedOn, UpdatedOn)
        OUTPUT inserted.Id INTO @NewOrder
        VALUES (@CustomerId, @AddressId, @DeliveryDate, 0, N'System', @Now, @Now);
        SELECT @OrderId = Id FROM @NewOrder;
        INSERT dbo.OrderItem (OrderId, BookId, Quantity, CreatedBy, CreatedOn, UpdatedOn)
        SELECT @OrderId, BookId, Quantity, N'System', @Now, @Now FROM @Items;
        DELETE i FROM dbo.ShoppingCartItem i JOIN @Items purchased ON purchased.Id = i.Id
        WHERE i.ShoppingCartId = @CartId;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

-- ============================================
-- Deferred FOREIGN KEY constraints (1)
-- ============================================
ALTER TABLE dbo.OfferStatusHistory ADD CONSTRAINT fk_dbo_OfferStatusHistory_OfferId_1 FOREIGN KEY (OfferId) REFERENCES dbo.Offer (Id);
