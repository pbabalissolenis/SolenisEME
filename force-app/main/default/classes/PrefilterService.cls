public with sharing class PrefilterService {

    // Cache active-user lookups in a single transaction
    private static Map<String, Boolean> senderIsActiveUserCache = new Map<String, Boolean>();

    public static Boolean shouldIgnore(ParsedEmail p, InboundEmailConfig__mdt cfg) {

        if (p == null) return true;

        String fromLower = (p.fromAddress == null) ? '' : p.fromAddress.toLowerCase();

        // Always ignore bounces
        if (fromLower.contains('mailer-daemon') || fromLower.contains('postmaster')) {
            return true;
        }

        // Auto reply suppression
        String autoSubmitted = header(p, 'auto-submitted');
        if (!String.isBlank(autoSubmitted) && autoSubmitted.toLowerCase() != 'no') {
            return true;
        }

        if (cfg == null) return false;

        // ✅ LOOP PREVENTION (Salesforce replies)
        if (cfg.IgnoreIfFromIsActiveUser__c) {

            Boolean senderIsUser = isActiveUserEmail(p.fromAddress);

            if (senderIsUser) {

                // 1) Ignore if Salesforce outbound headers exist
                if (hasAnyHeader(p, splitLines(cfg.IgnoreIfHeaderExists__c))) {
                    return true;
                }

                // 2) Backup: Ignore if body contains Salesforce thread tokens
                if (bodyContainsAny(p, splitLines(cfg.IgnoreIfBodyContains__c))) {
                    return true;
                }
            }
        }

        // Existing configurable filters
        if (containsAny(fromLower, splitLines(cfg.IgnoreFromContains__c))) {
            return true;
        }

        String subjLower = (p.subject == null) ? '' : p.subject.toLowerCase();
        if (containsAny(subjLower, splitLines(cfg.IgnoreSubjectContains__c))) {
            return true;
        }

        return false;
    }

    // ---------------------------
    // Helper Methods
    // ---------------------------

    private static Boolean hasAnyHeader(ParsedEmail p, List<String> headerNamesLower) {
        if (p == null || p.headers == null || headerNamesLower == null) return false;

        for (String h : headerNamesLower) {
            if (String.isBlank(h)) continue;
            String headerKey = h.trim().toLowerCase();
            if (p.headers.containsKey(headerKey)) {
                return true;
            }
        }
        return false;
    }

    private static Boolean bodyContainsAny(ParsedEmail p, List<String> needlesLower) {
        if (p == null || needlesLower == null || needlesLower.isEmpty()) return false;

        String plain = (p.plainBody == null) ? '' : p.plainBody.toLowerCase();
        String html  = (p.htmlBody == null) ? '' : p.htmlBody.toLowerCase();

        for (String n : needlesLower) {
            if (String.isBlank(n)) continue;
            String needle = n.trim().toLowerCase();
            if (plain.contains(needle) || html.contains(needle)) {
                return true;
            }
        }
        return false;
    }

    private static Boolean isActiveUserEmail(String email) {
        if (String.isBlank(email)) return false;

        String key = email.trim().toLowerCase();

        if (senderIsActiveUserCache.containsKey(key)) {
            return senderIsActiveUserCache.get(key);
        }

        List<User> users = [
            SELECT Id
            FROM User
            WHERE IsActive = true AND Email = :email
            LIMIT 1
        ];

        Boolean isUser = !users.isEmpty();
        senderIsActiveUserCache.put(key, isUser);
        return isUser;
    }

    private static String header(ParsedEmail p, String nameLower) {
        if (p.headers == null || !p.headers.containsKey(nameLower)) return null;

        List<String> values = p.headers.get(nameLower);
        return (values == null || values.isEmpty()) ? null : values[0];
    }

    private static List<String> splitLines(String s) {
        List<String> out = new List<String>();
        if (String.isBlank(s)) return out;

        for (String line : s.split('\\n')) {
            if (!String.isBlank(line)) {
                out.add(line.trim().toLowerCase());
            }
        }
        return out;
    }

    private static Boolean containsAny(String haystack, List<String> needles) {
        if (String.isBlank(haystack) || needles == null) return false;

        for (String n : needles) {
            if (!String.isBlank(n) && haystack.contains(n)) {
                return true;
            }
        }
        return false;
    }
}