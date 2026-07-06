global with sharing class InboundEmailService implements Messaging.InboundEmailHandler {
    global Messaging.InboundEmailResult handleInboundEmail(Messaging.InboundEmail email, Messaging.InboundEnvelope envelope) {
        Messaging.InboundEmailResult res = new Messaging.InboundEmailResult();
        try {
            ParsedEmail p = EmailParserService.parse(email, envelope);
            InboundEmailConfig__mdt cfg = InboundEmailConfigService.getConfig();
            if (PrefilterService.shouldIgnore(p, cfg)) { res.success = true; return res; }
            Set<String> configuredEsas = EsaMatcherService.getConfiguredEsas();
            List<String> orderedEsas = EsaMatcherService.matchEsasOrdered(p, configuredEsas, cfg);
            if (orderedEsas.isEmpty()) { res.success = true; return res; }
            String category = CategoryService.classify(p, cfg);
            
            InboundEmailReceiptService.ReceiptResult lockRes =
            InboundEmailReceiptService.acquireLock(p, orderedEsas);

            if (lockRes == null || lockRes.acquired == false) {
                res.success = true;
                return res; // already processed by another ESA invocation
            }

            CaseRouterService.processEmailForEsas(p, orderedEsas, category, cfg);
            res.success = true;
        } catch (Exception e) {
            res.success = false;
            res.message = 'Inbound processing failed: ' + e.getMessage();
        }
        return res;
    }
}