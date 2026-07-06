public with sharing class EmailParserService {

    public static ParsedEmail parse(Messaging.InboundEmail email, Messaging.InboundEnvelope envelope) {
        Map<String, List<String>> hdrs = new Map<String, List<String>>();
        if (email.headers != null) {
            for (Messaging.InboundEmail.Header h : email.headers) {
                if (h == null || h.name == null) continue;
                String k = h.name.toLowerCase();
                if (!hdrs.containsKey(k)) hdrs.put(k, new List<String>());
                hdrs.get(k).add(h.value);
            }
        }
        String[] ToAdd = email.toAddresses;
        String[] CcAdd = email.ccAddresses;
        
        return parseFromParts(
            email.fromAddress,
            ToAdd,
            CcAdd,
            email.subject,
            email.plainTextBody,
            email.htmlBody,
            hdrs,
            email.binaryAttachments,
            email.textAttachments
        );
    }

    // TESTABLE METHOD (no Messaging.InboundEmail.Header constructor required)
    public static ParsedEmail parseFromParts(
        String fromAddress,
        String[] toAddresses,
        String[] ccAddresses,
        String subject,
        String plainBody,
        String htmlBody,
        Map<String, List<String>> headers,
        Messaging.InboundEmail.BinaryAttachment[] binAtt,
        Messaging.InboundEmail.TextAttachment[] txtAtt
    ) {
        ParsedEmail p = new ParsedEmail();
        p.fromAddress = fromAddress;
        if (toAddresses != null) p.toAddresses.addAll(toAddresses);
        if (ccAddresses != null) p.ccAddresses.addAll(ccAddresses);
        p.subject = subject;
        p.plainBody = plainBody;
        p.htmlBody = htmlBody;

        if (binAtt != null) p.binaryAttachments.addAll(binAtt);
        if (txtAtt != null) p.textAttachments.addAll(txtAtt);

        if (headers != null) {
            Map<String, List<String>> norm = new Map<String, List<String>>();
            for (String hk : headers.keySet()) {
                if (hk == null) continue;
                norm.put(hk.toLowerCase(), headers.get(hk));
            }
            p.headers = norm;
        } else {
            p.headers = new Map<String, List<String>>();
        }

        p.messageId = ThreadingService.cleanMessageId(getFirstHeaderValue(p, 'message-id'));
        p.inReplyTo = ThreadingService.cleanMessageId(getFirstHeaderValue(p, 'in-reply-to'));
        String refsRaw = getFirstHeaderValue(p, 'references');
        p.references = String.isBlank(refsRaw) ? null : refsRaw;
        return p;
    }

    private static String getFirstHeaderValue(ParsedEmail p, String name) {
        if (p == null || p.headers == null) return null;
        if (!p.headers.containsKey(name)) return null;
        List<String> vals = p.headers.get(name);
        if (vals == null || vals.isEmpty()) return null;
        return vals[0];
    }
}