@IsTest
private class InboundEmailServiceTest {
    // Tests the prefilter logic without constructing Messaging.InboundEmail.Header
    @IsTest static void testPrefilterIgnoresAutoSubmittedAndOOO() {
        Map<String, List<String>> headers = new Map<String, List<String>>();
        headers.put('auto-submitted', new List<String>{ 'auto-replied' });
        headers.put('message-id', new List<String>{ '<abc@test>' });

        ParsedEmail p = EmailParserService.parseFromParts(
            'someone@example.com',
            new String[]{ 'orders@external.com' }, // <-- String[] (array) required
            null,
            'Out of Office',
            'I am out of office',
            null,
            headers,
            null,
            null
        );

        InboundEmailConfig__mdt cfg = InboundEmailConfig__mdt.getInstance('Default');
        Boolean shouldIgnore = PrefilterService.shouldIgnore(p, cfg);
        System.assertEquals(true, shouldIgnore, 'PrefilterService should ignore auto-submitted / OOO messages.');
    }

    // Tests parsing and threading without Header constructors
    @IsTest static void testParsingAndThreadingHeaders() {
        Map<String, List<String>> headers = new Map<String, List<String>>();
        headers.put('message-id', new List<String>{ '<msg1@test>' });
        headers.put('in-reply-to', new List<String>{ '<inreply@test>' });
        headers.put('references', new List<String>{ '<ref1@test> <ref2@test>' });

        ParsedEmail p = EmailParserService.parseFromParts(
            'user@ex.com',
            new String[]{ 'a@b.com' }, // <-- String[] (array)
            null,
            'Re: Your Order',
            'Body text',
            null,
            headers,
            null,
            null
        );

        // Basic assertions on parsed headers and threading
        System.assertEquals('msg1@test', p.messageId);
        System.assertEquals('inreply@test', p.inReplyTo);
        System.assertEquals('<ref1@test> <ref2@test>', p.references);

        String headerKey = ThreadingService.headerThreadKey(p);
        System.assertEquals('ref1@test', headerKey);

        String subjectKey = ThreadingService.normalizeSubject(p.subject);
        String threadKey = ThreadingService.buildThreadKey(p, 'orders@org', subjectKey);
        System.assertNotEquals(null, threadKey);
        System.assert(threadKey.length() > 0);
    }
}