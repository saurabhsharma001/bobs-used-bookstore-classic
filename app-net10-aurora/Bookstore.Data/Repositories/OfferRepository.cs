using Amazon.Auth.AccessControlPolicy;
using Bookstore.Domain;
using Bookstore.Domain.Offers;
using Bookstore.Domain.Orders;
using System;
using System.Collections.Generic;
using Microsoft.EntityFrameworkCore;
using System.Linq;
using System.Threading.Tasks;

namespace Bookstore.Data.Repositories
{
    public class OfferRepository : IOfferRepository
    {
        private readonly ApplicationDbContext dbContext;
        private readonly BookstoreProcedures procedures;

        public OfferRepository(ApplicationDbContext dbContext, BookstoreProcedures procedures)
        {
            this.dbContext = dbContext;
            this.procedures = procedures;
        }

        public async Task<OfferStatistics> GetStatisticsAsync()
        {
            var startOfMonth = DateTime.UtcNow.StartOfMonth();

            // EF Core cannot translate GroupBy(x => 1) with conditional counts; run the three counts directly.
            // An empty Offer table gives zeros, which matches the service's fallback of new OfferStatistics().
            var pendingOffers = await dbContext.Offer.CountAsync(y => y.OfferStatus == OfferStatus.PendingApproval);
            var offersThisMonth = await dbContext.Offer.CountAsync(y => y.CreatedOn >= startOfMonth);
            var offersTotal = await dbContext.Offer.CountAsync();

            return new OfferStatistics
            {
                PendingOffers = pendingOffers,
                OffersThisMonth = offersThisMonth,
                OffersTotal = offersTotal
            };
        }

        async Task IOfferRepository.AddAsync(Offer offer)
        {
            await Task.Run(() => dbContext.Offer.Add(offer));
        }

        Task<Offer> IOfferRepository.GetAsync(int id)
        {
            return dbContext.Offer.Include(x => x.Customer).SingleOrDefaultAsync(x => x.Id == id);
        }

        async Task<IPaginatedList<Offer>> IOfferRepository.ListAsync(OfferFilters filters, int pageIndex, int pageSize)
        {
            var query = dbContext.Offer.AsQueryable();

            if (!string.IsNullOrWhiteSpace(filters.Author))
            {
                query = query.Where(x => EF.Functions.ILike(x.Author, LikePattern.Contains(filters.Author), LikePattern.EscapeCharacter));
            }

            if (!string.IsNullOrWhiteSpace(filters.BookName))
            {
                query = query.Where(x => EF.Functions.ILike(x.BookName, LikePattern.Contains(filters.BookName), LikePattern.EscapeCharacter));
            }

            if (filters.ConditionId.HasValue)
            {
                query = query.Where(x => x.ConditionId == filters.ConditionId);
            }

            if (filters.GenreId.HasValue)
            {
                query = query.Where(x => x.GenreId == filters.GenreId);
            }

            if (filters.OfferStatus.HasValue)
            {
                query = query.Where(x => x.OfferStatus == filters.OfferStatus);
            }

            query = query.Include(x => x.Customer)
                .Include(x => x.Condition)
                .Include(x => x.Genre);
         
                

            var result = new PaginatedList<Offer>(query, pageIndex, pageSize);

            await result.PopulateAsync();

            return result;
        }

        async Task<IEnumerable<Offer>> IOfferRepository.ListAsync(string sub)
        {
            return await dbContext.Offer
                .Include(x => x.BookType)
                .Include(x => x.Genre)
                .Include(x => x.Condition)
                .Include(x => x.Publisher)
                .Where(x => x.Customer.Sub == sub)
                .ToListAsync();
        }

        Task IOfferRepository.UpdateStatusAsync(UpdateOfferStatusDto dto)
        {
            return procedures.UpdateOfferStatusAsync(dto);
        }

        async Task IOfferRepository.SaveChangesAsync()
        {
            await dbContext.SaveChangesAsync();
        }
    }
}