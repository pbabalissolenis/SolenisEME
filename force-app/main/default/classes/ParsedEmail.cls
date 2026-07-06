public class ParsedEmail {
    public String fromAddress;
    public List<String> toAddresses = new List<String>();
    public List<String> ccAddresses = new List<String>();
    public String subject;
    public String plainBody;
    public String htmlBody;
    public Map<String, List<String>> headers = new Map<String, List<String>>();
    public String messageId;
    public String inReplyTo;
    public String references;
    public List<Messaging.InboundEmail.BinaryAttachment> binaryAttachments = new List<Messaging.InboundEmail.BinaryAttachment>();
    public List<Messaging.InboundEmail.TextAttachment> textAttachments = new List<Messaging.InboundEmail.TextAttachment>();
}