@IsTest
private class InboundEmailReceiptServiceTest {
    @IsTest static void testAcquireLock_MessageId() {
        ParsedEmail p = new ParsedEmail();
        p.fromAddress = 'arsalan.ashfaq@live.com';
        p.subject = 'Test';
        p.plainBody = 'Hello';
        p.messageId = 'abc@test';

        Test.startTest();
        InboundEmailReceiptService.ReceiptResult r1 = InboundEmailReceiptService.acquireLock(p, new List<String>{'esa1@example.com','esa2@example.com'});
        InboundEmailReceiptService.ReceiptResult r2 = InboundEmailReceiptService.acquireLock(p, new List<String>{'esa1@example.com','esa2@example.com'});
        Test.stopTest();

        System.assertEquals(true, r1.acquired, 'First call should acquire lock');
        System.assertEquals(false, r2.acquired, 'Second call should not acquire lock');
        System.assertNotEquals(null, r1.fingerprint);
        System.assertEquals(r1.fingerprint, r2.fingerprint);
    }

    @IsTest static void testAcquireLock_FallbackHash() {
        ParsedEmail p = new ParsedEmail();
        p.fromAddress = 'someone@example.com';
        p.subject = 'Re: Something';
        p.plainBody = 'Body content';
        p.messageId = null;

        InboundEmailReceiptService.ReceiptResult r1 = InboundEmailReceiptService.acquireLock(p, new List<String>{'esa@example.com'});
        InboundEmailReceiptService.ReceiptResult r2 = InboundEmailReceiptService.acquireLock(p, new List<String>{'esa@example.com'});

        System.assertEquals(true, r1.acquired);
        System.assertEquals(false, r2.acquired);
        System.assert(r1.fingerprint != null && r1.fingerprint.startsWith('sha:'), 'Should use sha fingerprint when Message-ID missing');
    }
}