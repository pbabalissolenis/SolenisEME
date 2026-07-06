public with sharing class DedupeService {
    public static Boolean alreadyHasMessageId(String esa, String messageId) {
        if (String.isBlank(esa) || String.isBlank(messageId)) return false;
        return ![SELECT Id FROM EmailMessage WHERE MessageId__c = :messageId AND EmailServiceAddress__c = :esa LIMIT 1].isEmpty();
    }
}