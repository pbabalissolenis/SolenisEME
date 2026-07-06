public with sharing class ThreadingService {
    public static String normalizeSubject(String subject) {
        if (String.isBlank(subject)) return '';
        String s = subject.trim().toLowerCase();
        Boolean changed = true;
        while (changed) {
            changed = false;
            for (String prefix : new List<String>{'re:', 'fw:', 'fwd:', 'sandbox:', '[External]'}) {
                if (s.startsWith(prefix)) { s = s.substring(prefix.length()).trim(); changed = true; }
            }
        }
        //s = s.replaceAll('\\s+', ' ');
        s = s.replaceAll('\\[\\w+\\]\\s*', '');
        s = s.replaceAll('\\s+', ' ').trim();
        return s;
    }

    public static String cleanMessageId(String messageId) {
        if (String.isBlank(messageId)) return null;
        String m = messageId.trim();
        if (m.contains(' ')) m = m.split(' ')[0];
        if (m.startsWith('<') && m.endsWith('>') && m.length() > 2) m = m.substring(1, m.length()-1);
        return m;
    }

    public static String headerThreadKey(ParsedEmail p) {
        if (p == null) return null;
        String ref = firstReference(p);
        if (!String.isBlank(ref)) return ref;
        if (!String.isBlank(p.inReplyTo)) return p.inReplyTo;
        if (!String.isBlank(p.messageId)) return p.messageId;
        return null;
    }

    public static String buildThreadKey(ParsedEmail p, String esa, String subjectKey) {
        String headerKey = headerThreadKey(p);
        if (!String.isBlank(headerKey)) return headerKey;
        String base = ((p == null || p.fromAddress == null) ? '' : p.fromAddress.toLowerCase())
                      + '|' + (String.isBlank(subjectKey) ? '' : subjectKey)
                      + '|' + (String.isBlank(esa) ? '' : esa.toLowerCase());
        Blob digest = Crypto.generateDigest('SHA-256', Blob.valueOf(base));
        return EncodingUtil.convertToHex(digest);
    }

    private static String firstReference(ParsedEmail p) {
        if (p == null || p.headers == null) return null;
        if (p.headers.containsKey('references')) {
            List<String> vals = p.headers.get('references');
            if (vals != null && !vals.isEmpty()) {
                String refs = vals[0];
                if (!String.isBlank(refs)) {
                    String[] parts = refs.split('\\s+');
                    if (parts.size() > 0) {
                        String cleaned = cleanMessageId(parts[0]);
                        return cleaned;
                    }
                }
            }
        }
        return null;
    }
}