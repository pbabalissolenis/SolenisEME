public with sharing class CategoryService {

    public static final String TEMPLATE_API_NAME = 'Email_Case_Category_Classifier';

    // Valid categories returned by the prompt template.
    // The template is instructed to return exactly one of these words.
    private static final Set<String> VALID_CATEGORIES = new Set<String>{
        'Order', 'FollowUp', 'Complaint', 'Enquiry'
    };

    // Fallback when the LLM is unreachable, returns garbage, or the
    // prompt template is not configured.  Matches the template's own
    // "if uncertain, return Enquiry" instruction.
    private static final String FALLBACK = 'Enquiry';

    /**
     * Classifies an inbound email into one of four categories using the
     * Einstein Prompt Builder Flex template "Email_Case_Category_Classifier".
     *
     * The template receives the email subject, body, To addresses, and the
     * original recipient header, then returns a single word:
     *   Order | FollowUp | Complaint | Enquiry
     *
     * On any failure (missing permissions, LLM timeout, bad response) the
     * method returns the safe fallback "Enquiry" so email processing is
     * never blocked.
     */
    public static String classify(ParsedEmail p, InboundEmailConfig__mdt cfg) {

        if (p == null) return FALLBACK;

        try {
            // ── Build the four input parameters the template expects ──

            Map<String, ConnectApi.WrappedValue> inputParams =
                new Map<String, ConnectApi.WrappedValue>();

            // Required: subject
            ConnectApi.WrappedValue subj = new ConnectApi.WrappedValue();
            subj.value = (p.subject == null) ? '' : p.subject;
            inputParams.put('Input:subject', subj);

            // Required: body  (prefer HTML for richer context; fall back to plain)
            ConnectApi.WrappedValue bod = new ConnectApi.WrappedValue();
            String bodyText = '';
            if (!String.isBlank(p.htmlBody)) {
                bodyText = p.htmlBody;
            } else if (!String.isBlank(p.plainBody)) {
                bodyText = p.plainBody;
            }
            bod.value = bodyText;
            inputParams.put('Input:body', bod);

            // Optional: toAddress  (comma-separated To recipients)
            ConnectApi.WrappedValue toAddr = new ConnectApi.WrappedValue();
            toAddr.value = (p.toAddresses == null || p.toAddresses.isEmpty())
                ? ''
                : String.join(p.toAddresses, ', ');
            inputParams.put('Input:toAddress', toAddr);

            // Optional: originalRcpt  (first available original-recipient header)
            ConnectApi.WrappedValue origRcpt = new ConnectApi.WrappedValue();
            origRcpt.value = resolveOriginalRecipient(p);
            inputParams.put('Input:originalRcpt', origRcpt);

            // ── Call the Einstein Prompt Builder API ──

            ConnectApi.EinsteinPromptTemplateGenerationsInput genInput =
                new ConnectApi.EinsteinPromptTemplateGenerationsInput();
            genInput.isPreview = false;
            genInput.inputParams = inputParams;

            ConnectApi.EinsteinPromptTemplateGenerationsRepresentation resp =
                ConnectApi.EinsteinLLM.generateMessagesForPromptTemplate(
                    TEMPLATE_API_NAME,
                    genInput
                );

            // ── Parse the single-word response ──

            if (resp == null || resp.generations == null || resp.generations.isEmpty()) {
                return FALLBACK;
            }

            String raw = resp.generations[0].text;
            if (String.isBlank(raw)) return FALLBACK;

            // The template is instructed to return only one word, but LLMs
            // sometimes add whitespace, punctuation, or a trailing period.
            String cleaned = raw.trim()
                .replaceAll('[^a-zA-Z]', '');   // strip anything non-alpha

            // Match against valid categories (case-insensitive)
            for (String valid : VALID_CATEGORIES) {
                if (valid.equalsIgnoreCase(cleaned)) {
                    return valid;   // return the canonical casing
                }
            }

            // LLM returned something unexpected — use fallback
            return FALLBACK;

        } catch (Exception e) {
            // Permissions missing, LLM timeout, network error, etc.
            // Never block email processing because of classification failure.
            return FALLBACK;
        }
    }

    // ── Private helpers ──────────────────────────────────────────────

    /**
     * Extracts the original recipient address from trusted email headers.
     * Checks Delivered-To, X-Original-To, and Envelope-To in priority order.
     */
    private static String resolveOriginalRecipient(ParsedEmail p) {
        if (p.headers == null) return '';

        for (String hdr : new List<String>{
            'delivered-to', 'x-original-to', 'envelope-to'
        }) {
            if (p.headers.containsKey(hdr) && !p.headers.get(hdr).isEmpty()) {
                return p.headers.get(hdr)[0];
            }
        }
        return '';
    }
}
