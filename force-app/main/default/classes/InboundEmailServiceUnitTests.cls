@IsTest
private class InboundEmailServiceUnitTests {
    @IsTest static void testParseFromPartsAndThreading() {
        Map<String, List<String>> headers = new Map<String, List<String>>();
        headers.put('message-id', new List<String>{'<msg1@test>'});
        headers.put('in-reply-to', new List<String>{'<ir@t>'});
        headers.put('references', new List<String>{'<ref1@test> <ref2@test>'});

        ParsedEmail p = EmailParserService.parseFromParts('user@ex.com', new String[]{'a@b.com'}, null, 'Subject', 'body', null, headers, null, null);

        System.assertEquals('msg1@test', p.messageId);
        System.assertEquals('ir@t', p.inReplyTo);
        System.assertEquals('<ref1@test> <ref2@test>', p.references);

        String headerKey = ThreadingService.headerThreadKey(p);
        System.assertEquals('ref1@test', headerKey);

        String threadKey = ThreadingService.buildThreadKey(p, 'esa@org', ThreadingService.normalizeSubject(p.subject));
        System.assertNotEquals(null, threadKey);
    }
}