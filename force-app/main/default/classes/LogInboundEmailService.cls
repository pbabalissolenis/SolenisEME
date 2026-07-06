global class LogInboundEmailService implements Messaging.InboundEmailHandler {

    global Messaging.InboundEmailResult handleInboundEmail(
        Messaging.InboundEmail email,
        Messaging.InboundEnvelope envelope
    ) {
        Messaging.InboundEmailResult result = new Messaging.InboundEmailResult();
        result.success = true;

        try {
            String debugDump = buildDebugDump(email, envelope);

            // Write to debug log
            System.debug(LoggingLevel.ERROR, debugDump);

            // Reply to sender with the same dump
            sendReply(email, envelope, debugDump);

        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'ERROR processing inbound email: ' + e.getMessage());
            System.debug(LoggingLevel.ERROR, e.getStackTraceString());
            // Keep success=true unless you want the email service to fail the message
            result.success = true;
        }

        return result;
    }

    // -----------------------------
    // Build the debug dump
    // -----------------------------
    private static String buildDebugDump(Messaging.InboundEmail email, Messaging.InboundEnvelope envelope) {
        List<String> lines = new List<String>();

        lines.add('===== INBOUND EMAIL RECEIVED =====');
        lines.add('Envelope-From : ' + nullSafe(envelope.fromAddress));
        lines.add('Envelope-To   : ' + nullSafe(envelope.toAddress));
        lines.add('');

        // Exposed fields as pseudo-headers (always available)
        lines.add('--- Exposed Header-like Fields (Pseudo-Headers) ---');
        lines.add('From : ' + nullSafe(email.fromAddress));
        lines.add('From-Name : ' + nullSafe(email.fromName));
        lines.add('Reply-To : ' + nullSafe(email.replyTo));
        lines.add('To : ' + join(email.toAddresses));
        lines.add('Cc : ' + join(email.ccAddresses));
        // NOTE: BCC is not available on InboundEmail
        lines.add('Subject : ' + nullSafe(email.subject));
        lines.add('Message-Id : ' + nullSafe(email.messageId));
        lines.add('In-Reply-To : ' + nullSafe(email.inReplyTo));
        lines.add('References : ' + join(email.references));
        lines.add('');

        // Headers: your org exposes these as List<Messaging.InboundEmail.Header>
        lines.add('--- Parsed Headers (Name : Value) ---');
        for (String headerLine : formatHeaders(email.headers)) {
            lines.add(headerLine);
        }
        lines.add('');

        // Bodies
        lines.add('--- Bodies ---');
        lines.add('PlainTextBody (truncated):');
        lines.add(truncate(email.plainTextBody, 12000));
        lines.add('');
        lines.add('HtmlBody (truncated):');
        lines.add(truncate(email.htmlBody, 12000));
        lines.add('');

        // Attachments (metadata)
        lines.add('--- Attachments ---');
        Integer binCount = (email.binaryAttachments == null) ? 0 : email.binaryAttachments.size();
        Integer txtCount = (email.textAttachments == null) ? 0 : email.textAttachments.size();
        lines.add('BinaryAttachments : ' + String.valueOf(binCount));
        lines.add('TextAttachments : ' + String.valueOf(txtCount));

        if (binCount > 0) {
            Integer i = 0;
            for (Messaging.InboundEmail.BinaryAttachment a : email.binaryAttachments) {
                i++;
                lines.add('BinaryAttachment #' + i + ' : ' +
                    'fileName=' + nullSafe(a.fileName) + '; ' +
                    'mimeType=' + nullSafe(a.mimeTypeSubType) + '; ' +
                    'bytes=' + String.valueOf(a.body == null ? 0 : a.body.size())
                );
            }
        }

        if (txtCount > 0) {
            Integer i = 0;
            for (Messaging.InboundEmail.TextAttachment a : email.textAttachments) {
                i++;
                lines.add('TextAttachment #' + i + ' : ' +
                    'fileName=' + nullSafe(a.fileName) + '; ' +
                    'mimeType=' + nullSafe(a.mimeTypeSubType) + '; ' +
                    'chars=' + String.valueOf(a.body == null ? 0 : a.body.length())
                );
                lines.add('TextAttachment #' + i + ' Body (truncated):');
                lines.add(truncate(a.body, 4000));
            }
        }

        lines.add('');
        lines.add('===== END INBOUND EMAIL =====');

        return String.join(lines, '\n');
    }

    // -----------------------------
    // Output headers one-by-one: "Name : Value"
    // -----------------------------
    private static List<String> formatHeaders(List<Messaging.InboundEmail.Header> headers) {
        List<String> out = new List<String>();

        if (headers == null || headers.isEmpty()) {
            out.add('(no headers provided)');
            return out;
        }

        for (Messaging.InboundEmail.Header h : headers) {
            String name = (h == null || h.name == null) ? '(null)' : h.name.trim();
            String value = (h == null || h.value == null) ? '' : h.value.trim();
            out.add(name + ' : ' + truncate(value, 8000));
        }

        return out;
    }

    // -----------------------------
    // Reply sender with debug dump
    // -----------------------------
    private static void sendReply(
        Messaging.InboundEmail email,
        Messaging.InboundEnvelope envelope,
        String debugDump
    ) {
        String recipient = firstNonBlank(email.replyTo, email.fromAddress, envelope.fromAddress);

        if (String.isBlank(recipient)) {
            System.debug(LoggingLevel.ERROR, 'No sender address found; skipping reply.');
            return;
        }

        Messaging.SingleEmailMessage msg = new Messaging.SingleEmailMessage();
        msg.setToAddresses(new List<String>{ recipient });
        msg.setSubject('Re: ' + safeSubject(email.subject) + ' [Inbound Email Debug Dump]');
        msg.setPlainTextBody(truncate(debugDump, 100000)); // keep it under control

        // Threading best-effort
        if (!String.isBlank(email.messageId)) {
            msg.setInReplyTo(email.messageId);
        }

        Messaging.SendEmailResult[] results =
            Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ msg }, false);

        // Log send result details
        System.debug(LoggingLevel.ERROR, 'SendEmailResult size=' + String.valueOf(results == null ? 0 : results.size()));
        if (results != null && !results.isEmpty()) {
            System.debug(LoggingLevel.ERROR, 'SendEmailResult isSuccess=' + results[0].isSuccess());
            if (results[0].getErrors() != null) {
                for (Messaging.SendEmailError err : results[0].getErrors()) {
                    System.debug(LoggingLevel.ERROR, 'SendEmailError: ' + err.getMessage());
                }
            }
        }
    }

    // -----------------------------
    // Helpers
    // -----------------------------
    private static String join(List<String> vals) {
        return (vals == null) ? 'null' : String.join(vals, '; ');
    }

    private static String truncate(String s, Integer maxLen) {
        if (s == null) return 'null';
        if (maxLen == null || maxLen <= 0) return '';
        return (s.length() > maxLen) ? s.substring(0, maxLen) + '... [TRUNCATED]' : s;
    }

    private static String safeSubject(String subject) {
        return String.isBlank(subject) ? '(no subject)' : subject;
    }

    private static String firstNonBlank(String a, String b, String c) {
        if (!String.isBlank(a)) return a;
        if (!String.isBlank(b)) return b;
        return c;
    }

    private static String nullSafe(String s) {
        return s == null ? 'null' : s;
    }
}