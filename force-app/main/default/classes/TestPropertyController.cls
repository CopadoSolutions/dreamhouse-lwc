@isTest
private class TestPropertyController {
    private final static String MOCK_PICTURE_NAME = 'MockPictureName';

    public static void createProperties(Integer amount) {
        List<Property__c> properties = new List<Property__c>();
        for (Integer i = 0; i < amount; i++) {
            properties.add(
                new Property__c(
                    Name = 'Name ' + i,
                    Price__c = 20000,
                    Beds__c = 3,
                    Baths__c = 3
                )
            );
        }
        insert properties;
    }

    @isTest
    static void testGetPagedPropertyList() {
        Profile standardUserProfile = [
            SELECT Name, Id
            FROM Profile
            WHERE
                UserType = 'Standard'
                AND PermissionsPrivacyDataAccess = FALSE
                AND PermissionsSubmitMacrosAllowed = TRUE
                AND PermissionsMassInlineEdit = TRUE
            LIMIT 1
        ];
        User testUser = new User(
            Alias = 'standt',
            Email = 'standarduser@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Testing',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = standardUserProfile.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'standarduser@dreamhouse-testorg.com'
        );
        insert testUser;
        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'dreamhouse'
        ];
        insert new PermissionSetAssignment(
            AssigneeId = testUser.Id,
            PermissionSetId = ps.Id
        );

        // Insert test properties as admin
        System.runAs(new User(Id = UserInfo.getUserId())) {
            TestPropertyController.createProperties(5);
        }
        // Read properties as test user
        System.runAs(testUser) {
            Test.startTest();
            PagedResult result = PropertyController.getPagedPropertyList(
                '',
                999999,
                0,
                0,
                10,
                1,
                null,
                null
            );
            Test.stopTest();
            Assert.areEqual(5, result.records.size());
        }
    }

    @isTest
    static void testGetPagedPropertyListDefaultPageSize() {
        TestPropertyController.createProperties(15);

        Test.startTest();
        PagedResult result = PropertyController.getPagedPropertyList(
            '',
            999999,
            0,
            0,
            null,
            1,
            null,
            null
        );
        Test.stopTest();

        Assert.areEqual(12, result.pageSize);
        Assert.areEqual(12, result.records.size());
        Assert.areEqual(15, result.totalItemCount);
    }

    @isTest
    static void testGetPagedPropertyListSortOptions() {
        insert new List<Property__c>{
            new Property__c(Name = 'Low', Price__c = 10000, Beds__c = 4, Baths__c = 2),
            new Property__c(Name = 'High', Price__c = 30000, Beds__c = 2, Baths__c = 2),
            new Property__c(Name = 'Middle', Price__c = 20000, Beds__c = 3, Baths__c = 2)
        };

        Test.startTest();
        PagedResult priceAscending = PropertyController.getPagedPropertyList(
            '', 999999, 0, 0, 10, 1, 'Price__c', 'ASC'
        );
        PagedResult priceDescending = PropertyController.getPagedPropertyList(
            '', 999999, 0, 0, 10, 1, 'Price__c', 'DESC'
        );
        PagedResult bedsAscending = PropertyController.getPagedPropertyList(
            '', 999999, 0, 0, 10, 1, 'Beds__c', 'ASC'
        );
        PagedResult bedsDescending = PropertyController.getPagedPropertyList(
            '', 999999, 0, 0, 10, 1, 'Beds__c', 'DESC'
        );
        PagedResult defaultSort = PropertyController.getPagedPropertyList(
            '', 999999, 0, 0, 10, 1, 'Invalid__c', 'INVALID'
        );
        Test.stopTest();

        Assert.areEqual(10000, ((Property__c) priceAscending.records[0]).Price__c);
        Assert.areEqual(30000, ((Property__c) priceDescending.records[0]).Price__c);
        Assert.areEqual(2, ((Property__c) bedsAscending.records[0]).Beds__c);
        Assert.areEqual(4, ((Property__c) bedsDescending.records[0]).Beds__c);
        Assert.areEqual(10000, ((Property__c) defaultSort.records[0]).Price__c);
    }

    @isTest
    static void testGetPicturesNoResults() {
        Property__c property = new Property__c(Name = 'Name');
        insert property;

        Test.startTest();
        List<ContentVersion> items = PropertyController.getPictures(
            property.Id
        );
        Test.stopTest();

        Assert.isNull(items);
    }

    @isTest
    static void testGetPicturesWithResults() {
        Property__c property = new Property__c(Name = 'Name');
        insert property;

        // Insert mock picture
        ContentVersion picture = new Contentversion();
        picture.Title = MOCK_PICTURE_NAME;
        picture.PathOnClient = 'picture.png';
        picture.Versiondata = EncodingUtil.base64Decode('MockValue');
        insert picture;

        // Link picture to property record
        List<ContentDocument> documents = [
            SELECT Id, Title, LatestPublishedVersionId
            FROM ContentDocument
            LIMIT 1
        ];
        ContentDocumentLink link = new ContentDocumentLink();
        link.LinkedEntityId = property.Id;
        link.ContentDocumentId = documents[0].Id;
        link.shareType = 'V';
        insert link;

        Test.startTest();
        List<ContentVersion> items = PropertyController.getPictures(
            property.Id
        );
        Test.stopTest();

        Assert.areEqual(1, items.size());
        Assert.areEqual(MOCK_PICTURE_NAME, items[0].Title);
    }

    @isTest
    static void testGetSimilarProperties() {
        Property__c currentProperty = new Property__c(
            Name = 'Current',
            City__c = 'San Francisco',
            Price__c = 500000,
            Beds__c = 3,
            Baths__c = 2
        );
        Property__c lowerMatch = new Property__c(
            Name = 'Lower Match',
            City__c = 'San Francisco',
            Price__c = 400000,
            Beds__c = 2,
            Baths__c = 1
        );
        Property__c higherMatch = new Property__c(
            Name = 'Higher Match',
            City__c = 'San Francisco',
            Price__c = 600000,
            Beds__c = 4,
            Baths__c = 3
        );
        Property__c outsidePrice = new Property__c(
            Name = 'Outside Price',
            City__c = 'San Francisco',
            Price__c = 100000,
            Beds__c = 1,
            Baths__c = 1
        );
        Property__c outsideCity = new Property__c(
            Name = 'Outside City',
            City__c = 'Oakland',
            Price__c = 500000,
            Beds__c = 3,
            Baths__c = 2
        );
        insert new List<Property__c>{
            currentProperty,
            lowerMatch,
            higherMatch,
            outsidePrice,
            outsideCity
        };

        Test.startTest();
        List<Property__c> similar = PropertyController.getSimilarProperties(
            currentProperty.Id
        );
        Test.stopTest();

        Assert.areEqual(2, similar.size(), 'Expected only in-range matches');
        Assert.areEqual(lowerMatch.Id, similar[0].Id);
        Assert.areEqual(higherMatch.Id, similar[1].Id);
        for (Property__c property : similar) {
            Assert.areNotEqual(currentProperty.Id, property.Id);
            Assert.areEqual('San Francisco', property.City__c);
        }
    }
}