public with sharing class InboundEmailReceiptService {
    public class ReceiptResult {
        public Boolean acquired;
        public String fingerprint;
    }

    /**
     * Returns acquired=false when another execution already processed this email.
     * Fingerprint preference:
     *  1) Clean Message-ID header (best)
     *  2) SHA-256(from|normalizedSubject|bodyHash)
     */
    public static ReceiptResult acquireLock(ParsedEmail p, List<String> orderedEsas) {
        ReceiptResult r = new ReceiptResult();
        r.acquired = false;
        r.fingerprint = null;

        if (p == null) return r;

        String subjectKey = ThreadingService.normalizeSubject(p.subject);
        String bodyHash = hashBody(p);
        String fp = !String.isBlank(p.messageId)
            ? ('mid:' + p.messageId.toLowerCase())
            : ('sha:' + sha256(((p.fromAddress == null) ? '' : p.fromAddress.toLowerCase()) + '|' + subjectKey + '|' + bodyHash));

        InboundEmailReceipt__c rec = new InboundEmailReceipt__c();
        rec.ExternalId__c = fp;
        rec.MessageId__c = p.messageId;
        rec.FromAddress__c = p.fromAddress;
        rec.SubjectKey__c = subjectKey;
        rec.BodyHash__c = bodyHash;
        rec.ProcessedAt__c = System.now();
        if (orderedEsas != null && !orderedEsas.isEmpty()) {
            rec.EsaMatches__c = String.join(orderedEsas, ';');
        }

        try {
            insert rec;
            r.acquired = true;
            r.fingerprint = fp;
            return r;
        } catch (DmlException e) {
            // Duplicate external id => lock already held
            // Common message: DUPLICATE_VALUE, duplicate value found: ExternalId__c duplicates value on record with id: ...
            if (e.getDmlType(0) == StatusCode.DUPLICATE_VALUE) {
                r.acquired = false;
                r.fingerprint = fp;
                return r;
            }
            throw e;
        }
    }

    private static String sha256(String input) {
        Blob b = Crypto.generateDigest('SHA-256', Blob.valueOf(input == null ? '' : input));
        return EncodingUtil.convertToHex(b);
    }

    private static String hashBody(ParsedEmail p) {
        if (p == null) return sha256('');
        String body = !String.isBlank(p.plainBody) ? p.plainBody : (p.htmlBody == null ? '' : p.htmlBody);
        // avoid huge digest cost by truncating to 10k chars
        if (body != null && body.length() > 10000) body = body.substring(0, 10000);
        return sha256(body == null ? '' : body);
    }
}