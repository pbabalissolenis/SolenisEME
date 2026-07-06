public with sharing class CaseRouterService {
    public class RoutingContext { public Id parentCaseId; }

    public static void processEmailForEsas(ParsedEmail p, List<String> orderedEsas, String category, InboundEmailConfig__mdt cfg) {
        if (orderedEsas == null || orderedEsas.isEmpty()) return;
        Integer closedRecentDays = (cfg == null || cfg.ClosedRecentDays__c == null) ? 3 : Integer.valueOf(cfg.ClosedRecentDays__c);
        Integer fallbackDays = (cfg == null || cfg.FallbackMatchWindowDays__c == null) ? 30 : Integer.valueOf(cfg.FallbackMatchWindowDays__c);
        String subjectKey = ThreadingService.normalizeSubject(p.subject);
        String headerKey = ThreadingService.headerThreadKey(p);

        RoutingContext ctx = new RoutingContext();
        if (!String.isBlank(headerKey)) {
            List<Case> existing = [SELECT Id, ParentId, CreatedDate FROM Case WHERE ThreadId__c = :headerKey ORDER BY CreatedDate ASC LIMIT 1];
            if (!existing.isEmpty()) ctx.parentCaseId = existing[0].Id;
        }

        for (Integer i=0; i<orderedEsas.size(); i++) {
            String esa = orderedEsas[i];

            // Dedup: if this exact email (Message-ID) already exists for this ESA, ignore.
            if (!String.isBlank(p.messageId) && DedupeService.alreadyHasMessageId(esa, p.messageId)) continue;

            String threadKey = ThreadingService.buildThreadKey(p, esa, subjectKey);
            Case c = findExisting(p, esa, category, threadKey, subjectKey, fallbackDays);

            if (c == null) {
                if (ctx.parentCaseId == null && i == 0) {
                    c = createNewCase(p, esa, category, threadKey, subjectKey, null);
                    ctx.parentCaseId = c.Id;
                } else {
                    if (ctx.parentCaseId == null) {
                        Case parent = createNewCase(p, esa, category, threadKey, subjectKey, null);
                        ctx.parentCaseId = parent.Id;
                        c = parent;
                    } else {
                        c = createNewCase(p, esa, category, threadKey, subjectKey, ctx.parentCaseId);
                    }
                }
            } else {
                if (c.IsClosed) {
                    if ('Order'.equalsIgnoreCase(category)) {
                        c = createNewCase(p, esa, category, threadKey, subjectKey, ctx.parentCaseId);
                        if (ctx.parentCaseId == null) ctx.parentCaseId = c.Id;
                    } else {
                        if (c.ClosedDate != null && c.ClosedDate >= System.now().addDays(-closedRecentDays)) {
                            c.Status = 'Reopened'; // TODO org value
                            update c;
                        } else {
                            c = createNewCase(p, esa, category, threadKey, subjectKey, ctx.parentCaseId);
                            if (ctx.parentCaseId == null) ctx.parentCaseId = c.Id;
                        }
                    }
                } else {
                    if (ctx.parentCaseId == null) ctx.parentCaseId = (c.ParentId == null ? c.Id : c.ParentId);
                }
            }

            Id emId = EmailMessageService.createIncomingEmailMessage(p, c.Id, esa, category, threadKey);
            AttachmentService.saveAttachmentsAsFiles(p, c.Id, emId);
            c.LastInboundEmailAt__c = System.now();
            update c;
        }
    }

    private static Case findExisting(ParsedEmail p, String esa, String category, String threadKey, String subjectKey, Integer fallbackDays) {
        List<Case> primary = [
            SELECT Id, Status, IsClosed, ClosedDate, ParentId
            FROM Case
            WHERE ThreadId__c = :threadKey
              AND EmailServiceAddress__c = :esa
              AND SourceEmailFrom__c = :p.fromAddress
              AND Mail_Category__c = :category
            LIMIT 1
        ];
        if (!primary.isEmpty()) return primary[0];
        DateTime cutoff = System.now().addDays(-fallbackDays);
        List<Case> secondary = [
            SELECT Id, Status, IsClosed, ClosedDate, ParentId
            FROM Case
            WHERE SubjectKey__c = :subjectKey
              AND EmailServiceAddress__c = :esa
              AND SourceEmailFrom__c = :p.fromAddress
              AND LastInboundEmailAt__c >= :cutoff
            LIMIT 1
        ];
        return secondary.isEmpty() ? null : secondary[0];
    }

    private static Case createNewCase(ParsedEmail p, String esa, String category, String threadKey, String subjectKey, Id parentId) {
        Case c = new Case();
        c.Subject = p.subject;
        c.Origin = 'Email';
        c.EmailServiceAddress__c = esa;
        c.Mail_Category__c = category;
        c.ThreadId__c = threadKey;
        c.SubjectKey__c = subjectKey;
        c.SourceEmailFrom__c = p.fromAddress;
        c.LastInboundEmailAt__c = System.now();
        c.ParentId = parentId;
        insert c;
        return c;
    }
}