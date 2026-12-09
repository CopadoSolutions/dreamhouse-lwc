@isTest
private with sharing class PriceFormatterTest {
    @isTest
    static void formatsPrices() {
        Assert.areEqual('', PriceFormatter.format(null));
        Assert.areEqual('$250,000', PriceFormatter.format(250000));
        Assert.areEqual('$0', PriceFormatter.format(0));
    }
}