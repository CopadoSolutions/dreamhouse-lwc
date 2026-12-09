public with sharing class PropertyController {
    private static final Decimal DEFAULT_MAX_PRICE = 9999999;
    private static final Integer DEFAULT_PAGE_SIZE = 12;

    /**
     * Endpoint that retrieves a paged and filtered list of properties
     * @param searchKey String used for searching on property title, city and tags
     * @param maxPrice Maximum price
     * @param minBedrooms Minimum number of bedrooms
     * @param minBathrooms Minimum number of bathrooms
     * @param pageSize Number of properties per page
     * @param pageNumber Page number
     * @param sortBy Optional sort field: Price__c or Beds__c
     * @param sortDirection Optional sort direction: ASC or DESC
     * @return PagedResult object holding the paged and filtered list of properties
     */
    @AuraEnabled(cacheable=true scope='global')
    public static PagedResult getPagedPropertyList(
        String searchKey,
        Decimal maxPrice,
        Integer minBedrooms,
        Integer minBathrooms,
        Integer pageSize,
        Integer pageNumber,
        String sortBy,
        String sortDirection
    ) {
        // Normalize inputs
        Decimal safeMaxPrice = maxPrice ?? DEFAULT_MAX_PRICE;
        Integer safeMinBedrooms = minBedrooms ?? 0;
        Integer safeMinBathrooms = minBathrooms ?? 0;
        Integer safePageSize = pageSize ?? DEFAULT_PAGE_SIZE;
        Integer safePageNumber = pageNumber ?? 1;
        Boolean sortByBeds = sortBy == 'Beds__c';
        Boolean sortDescending = sortDirection == 'DESC';

        String searchPattern = '%' + searchKey + '%';
        Integer offset = (safePageNumber - 1) * safePageSize;

        PagedResult result = new PagedResult();
        result.pageSize = safePageSize;
        result.pageNumber = safePageNumber;
        result.totalItemCount = [
            SELECT COUNT()
            FROM Property__c
            WHERE
                (Name LIKE :searchPattern
                OR City__c LIKE :searchPattern
                OR Tags__c LIKE :searchPattern)
                AND Price__c <= :safeMaxPrice
                AND Beds__c >= :safeMinBedrooms
                AND Baths__c >= :safeMinBathrooms
        ];
        if (sortByBeds) {
            if (sortDescending) {
                result.records = [
                    SELECT
                        Id, Name, Address__c, City__c, State__c,
                        Description__c, Price__c, Baths__c, Beds__c,
                        Thumbnail__c, Location__Latitude__s, Location__Longitude__s
                    FROM Property__c
                    WHERE
                        (Name LIKE :searchPattern
                        OR City__c LIKE :searchPattern
                        OR Tags__c LIKE :searchPattern)
                        AND Price__c <= :safeMaxPrice
                        AND Beds__c >= :safeMinBedrooms
                        AND Baths__c >= :safeMinBathrooms
                    WITH USER_MODE
                    ORDER BY Beds__c DESC
                    LIMIT :safePageSize
                    OFFSET :offset
                ];
            } else {
                result.records = [
                    SELECT
                        Id, Name, Address__c, City__c, State__c,
                        Description__c, Price__c, Baths__c, Beds__c,
                        Thumbnail__c, Location__Latitude__s, Location__Longitude__s
                    FROM Property__c
                    WHERE
                        (Name LIKE :searchPattern
                        OR City__c LIKE :searchPattern
                        OR Tags__c LIKE :searchPattern)
                        AND Price__c <= :safeMaxPrice
                        AND Beds__c >= :safeMinBedrooms
                        AND Baths__c >= :safeMinBathrooms
                    WITH USER_MODE
                    ORDER BY Beds__c ASC
                    LIMIT :safePageSize
                    OFFSET :offset
                ];
        }
        } else if (sortDescending) {
            result.records = [
                SELECT
                    Id, Name, Address__c, City__c, State__c,
                    Description__c, Price__c, Baths__c, Beds__c,
                    Thumbnail__c, Location__Latitude__s, Location__Longitude__s
                FROM Property__c
                WHERE
                    (Name LIKE :searchPattern
                    OR City__c LIKE :searchPattern
                    OR Tags__c LIKE :searchPattern)
                    AND Price__c <= :safeMaxPrice
                    AND Beds__c >= :safeMinBedrooms
                    AND Baths__c >= :safeMinBathrooms
                WITH USER_MODE
                ORDER BY Price__c DESC
                LIMIT :safePageSize
                OFFSET :offset
            ];
        } else {
            result.records = [
                SELECT
                    Id, Name, Address__c, City__c, State__c,
                    Description__c, Price__c, Baths__c, Beds__c,
                    Thumbnail__c, Location__Latitude__s, Location__Longitude__s
                FROM Property__c
                WHERE
                    (Name LIKE :searchPattern
                    OR City__c LIKE :searchPattern
                    OR Tags__c LIKE :searchPattern)
                    AND Price__c <= :safeMaxPrice
                    AND Beds__c >= :safeMinBedrooms
                    AND Baths__c >= :safeMinBathrooms
                WITH USER_MODE
                ORDER BY Price__c ASC
                LIMIT :safePageSize
                OFFSET :offset
            ];
        }
        return result;
    }

    /**
     * Endpoint that retrieves pictures associated with a property
     * @param propertyId Property Id
     * @return List of ContentVersion holding the pictures
     */
    @AuraEnabled(cacheable=true scope='global')
    public static List<ContentVersion> getPictures(Id propertyId) {
        List<ContentDocumentLink> links = [
            SELECT Id, LinkedEntityId, ContentDocument.Title
            FROM ContentDocumentLink
            WHERE
                LinkedEntityId = :propertyId
                AND ContentDocument.FileType IN ('PNG', 'JPG', 'GIF')
            WITH USER_MODE
        ];

        if (links.isEmpty()) {
            return null;
        }

        Set<Id> contentIds = new Set<Id>();

        for (ContentDocumentLink link : links) {
            contentIds.add(link.ContentDocumentId);
        }

        return [
            SELECT Id, Title
            FROM ContentVersion
            WHERE ContentDocumentId IN :contentIds AND IsLatest = TRUE
            WITH USER_MODE
            ORDER BY CreatedDate
        ];
    }

    /**
     * Endpoint that retrieves up to five similar properties in the same city
     * whose price is within 20% of the given property, excluding that property.
     * @param propertyId Property Id
     * @return List of similar Property__c records ordered by price
     */
    @AuraEnabled(cacheable=true scope='global')
    public static List<Property__c> getSimilarProperties(Id propertyId) {
        if (propertyId == null) {
            return new List<Property__c>();
        }

        List<Property__c> currentProperties = [
            SELECT City__c, Price__c
            FROM Property__c
            WHERE Id = :propertyId
            WITH USER_MODE
            LIMIT 1
        ];
        if (
            currentProperties.isEmpty() ||
            currentProperties[0].Price__c == null
        ) {
            return new List<Property__c>();
        }

        Property__c currentProperty = currentProperties[0];
        Decimal minPrice = currentProperty.Price__c * 0.8;
        Decimal maxPrice = currentProperty.Price__c * 1.2;
        String city = currentProperty.City__c;

        return [
            SELECT
                Id,
                Name,
                Address__c,
                City__c,
                State__c,
                Description__c,
                Price__c,
                Baths__c,
                Beds__c,
                Thumbnail__c
            FROM Property__c
            WHERE
                Id != :propertyId
                AND City__c = :city
                AND Price__c >= :minPrice
                AND Price__c <= :maxPrice
            WITH USER_MODE
            ORDER BY Price__c
            LIMIT 5
        ];
    }
}