public with sharing class AttachmentService {
    public static void saveAttachmentsAsFiles(ParsedEmail p, Id caseId, Id emailMessageId) {
        if (p == null) return;
        List<ContentVersion> cvs = new List<ContentVersion>();

        for (Messaging.InboundEmail.BinaryAttachment ba : p.binaryAttachments) {
            if (ba == null || ba.body == null) continue;
            ContentVersion cv = new ContentVersion();
            cv.Title = String.isBlank(ba.fileName) ? 'attachment' : ba.fileName;
            cv.PathOnClient = '/' + cv.Title;
            cv.VersionData = ba.body;
            cvs.add(cv);
        }

        for (Messaging.InboundEmail.TextAttachment ta : p.textAttachments) {
            if (ta == null || ta.body == null) continue;
            ContentVersion cv = new ContentVersion();
            cv.Title = String.isBlank(ta.fileName) ? 'attachment.txt' : ta.fileName;
            cv.PathOnClient = '/' + cv.Title;
            cv.VersionData = Blob.valueOf(ta.body);
            cvs.add(cv);
        }

        if (cvs.isEmpty()) return;

        insert cvs;

        List<ContentDocumentLink> links = new List<ContentDocumentLink>();
        for (ContentVersion cvInserted : [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id IN :cvs]) {
            links.add(new ContentDocumentLink(ContentDocumentId=cvInserted.ContentDocumentId, LinkedEntityId=caseId, ShareType='V', Visibility='AllUsers'));
            if (emailMessageId != null) {
                links.add(new ContentDocumentLink(ContentDocumentId=cvInserted.ContentDocumentId, LinkedEntityId=emailMessageId, ShareType='V', Visibility='AllUsers'));
            }
        }
        insert links;
    }
}