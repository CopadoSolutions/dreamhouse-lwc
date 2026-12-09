public with sharing class PriceFormatter {
    public static String format(Decimal price) {
        if (price == null) {
            return '';
        }
        String formattedPrice = price.setScale(0).format();
        return '$' + formattedPrice.replace('.', ',');
    }
}