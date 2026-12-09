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
        Map<String, Schema.SObjectField> propertyFields = Schema.SObjectType.Property__c.fields.getMap();
        String safeSortBy = propertyFields.containsKey('price__c')
            ? 'Price__c'
            : 'Name';
        String safeSortDirection = 'ASC';

        if (sortBy != null) {
            if (
                sortBy.equalsIgnoreCase('Beds__c') &&
                propertyFields.containsKey('beds__c')
            ) {
                safeSortBy = 'Beds__c';
            } else if (
                sortBy.equalsIgnoreCase('Price__c') &&
                propertyFields.containsKey('price__c')
            ) {
                safeSortBy = 'Price__c';
            }
        }
        if (sortDirection != null && sortDirection.equalsIgnoreCase('DESC')) {
            safeSortDirection = 'DESC';
        }

        String searchPattern = '%' + searchKey + '%';
        Integer offset = (safePageNumber - 1) * safePageSize;
        List<String> searchFields = new List<String>{ 'Name' };
        if (propertyFields.containsKey('city__c')) {
            searchFields.add('City__c');
        }
        String searchCondition = '(Name LIKE :searchPattern';
        for (Integer i = 1; i < searchFields.size(); i++) {
            searchCondition +=
                ' OR ' +
                searchFields[i] +
                ' LIKE :searchPattern';
        }
        searchCondition += ')';

        PagedResult result = new PagedResult();
        result.pageSize = safePageSize;
        result.pageNumber = safePageNumber;
        List<String> filterConditions = new List<String>{ searchCondition };
        if (propertyFields.containsKey('price__c')) {
            filterConditions.add('Price__c <= :safeMaxPrice');
        }
        if (propertyFields.containsKey('beds__c')) {
            filterConditions.add('Beds__c >= :safeMinBedrooms');
        }
        if (propertyFields.containsKey('baths__c')) {
            filterConditions.add('Baths__c >= :safeMinBathrooms');
        }
        String countQuery =
            'SELECT COUNT() FROM Property__c WHERE ' +
            String.join(filterConditions, ' AND ');
        result.totalItemCount = Database.countQuery(countQuery);
        List<String> selectedFields = new List<String>{ 'Id', 'Name' };
        List<String> optionalFields = new List<String>{
            'Address__c',
            'City__c',
            'State__c',
            'Description__c',
            'Thumbnail__c',
            'Price__c',
            'Baths__c',
            'Beds__c'
        };
        for (String optionalField : optionalFields) {
            if (propertyFields.containsKey(optionalField.toLowerCase())) {
                selectedFields.add(optionalField);
            }
        }
        String recordsQuery =
            'SELECT ' +
            String.join(selectedFields, ', ') +
            ' FROM Property__c WHERE ' +
            String.join(filterConditions, ' AND ') +
            ' ' +
            'WITH USER_MODE ORDER BY ' +
            safeSortBy +
            ' ' +
            safeSortDirection +
            ' LIMIT :safePageSize OFFSET :offset';
        result.records = Database.query(recordsQuery);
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