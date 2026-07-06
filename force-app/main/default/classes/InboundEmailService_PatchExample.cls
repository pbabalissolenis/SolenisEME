/**
 * PATCH EXAMPLE ONLY.
 * Copy the acquireLock() block into your existing InboundEmailService after ESA matching and before case routing.
 */
global with sharing class InboundEmailService_PatchExample implements Messaging.InboundEmailHandler {
    global Messaging.InboundEmailResult handleInboundEmail(Messaging.InboundEmail email, Messaging.InboundEnvelope envelope) {
        Messaging.InboundEmailResult res = new Messaging.InboundEmailResult();
        ParsedEmail p = EmailParserService.parse(email, envelope);

        // You already do: cfg + Prefilter + ESA matching
        Set<String> configuredEsas = EsaMatcherService.getConfiguredEsas();
        InboundEmailConfig__mdt cfg = InboundEmailConfigService.getConfig();
        List<String> orderedEsas = EsaMatcherService.matchEsasOrdered(p, configuredEsas, cfg);
        if (orderedEsas.isEmpty()) { res.success = true; return res; }

        // ✅ GLOBAL RUN-ONCE LOCK (prevents duplicate processing across ESA invocations)
        InboundEmailReceiptService.ReceiptResult lockRes = InboundEmailReceiptService.acquireLock(p, orderedEsas);
        if (lockRes == null || lockRes.acquired == false) {
            res.success = true; // already processed by another ESA invocation
            return res;
        }

        // Continue with your routing logic...
        String category = CategoryService.classify(p, cfg);
        CaseRouterService.processEmailForEsas(p, orderedEsas, category, cfg);

        res.success = true;
        return res;
    }
}