public with sharing class EmailMessageService {
    public static Id createIncomingEmailMessage(ParsedEmail p, Id caseId, String esa, String category, String threadKey) {
        EmailMessage em = new EmailMessage();
        em.ParentId = caseId;
        em.Incoming = true;
        em.FromAddress = p.fromAddress;
        em.ToAddress = String.join(p.toAddresses, ';');
        em.CcAddress = String.join(p.ccAddresses, ';');
        em.Subject = p.subject;
        em.TextBody = p.plainBody;
        em.HtmlBody = p.htmlBody;
        em.MessageId__c = p.messageId;
        em.EmailServiceAddress__c = esa;
        em.Category__c = category;
        em.ThreadId__c = threadKey;
        insert em;
        return em.Id;
    }
}