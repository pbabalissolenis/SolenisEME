public with sharing class EsaMatcherService {
    public static Set<String> getConfiguredEsas() {
        Set<String> esas = new Set<String>();
        for (EmailServicesAddress esa : [SELECT LocalPart, EmailDomainName FROM EmailServicesAddress WHERE IsActive = true]) {
            esas.add((esa.LocalPart + '@' + esa.EmailDomainName).toLowerCase());
        }
        return esas;
    }
    public static List<String> matchEsasOrdered(ParsedEmail p, Set<String> configuredEsas, InboundEmailConfig__mdt cfg) {
        List<String> ordered = new List<String>();
        Set<String> seen = new Set<String>();
        if (p == null || configuredEsas == null || configuredEsas.isEmpty()) return ordered;
        for (String a : p.toAddresses) addOrdered(a, configuredEsas, ordered, seen);
        for (String a : p.ccAddresses) addOrdered(a, configuredEsas, ordered, seen);
        if (cfg != null && cfg.EnableHeaderEsaMatching__c && !String.isBlank(cfg.HeaderAllowlist__c)) {
            for (String h : cfg.HeaderAllowlist__c.split('\n')) {
                if (String.isBlank(h)) continue;
                String headerName = h.trim().toLowerCase();
                if (p.headers != null && p.headers.containsKey(headerName)) {
                    for (String v : p.headers.get(headerName)) {
                        for (String extracted : EmailUtil.extractEmails(v)) addOrdered(extracted, configuredEsas, ordered, seen);
                    }
                }
            }
        }
        return ordered;
    }
    private static void addOrdered(String address, Set<String> configured, List<String> ordered, Set<String> seen) {
        if (String.isBlank(address)) return;
        String a = address.trim().toLowerCase();
        if (configured.contains(a) && !seen.contains(a)) { ordered.add(a); seen.add(a); }
    }
}