# Legacy CCM Flow Process Document

This document describes the legacy Salesforce flow-based email-processing solution in the `ccm` project. These flows belong to the old implementation that relied on standard Email-to-Case plus `EmailMessage` record-triggered automation.

The new target-state solution is the Apex email service and related classes. This document is intended to preserve the legacy process details for migration analysis, impact assessment, and post-cutover support.

## Flow Inventory

1. `CCM - Update Case Description and Unread Case Indicator`
2. `Conga | Close Task After Email is Sent`
3. `Update Related Lilleborg Closed Case to Reopen`
4. `Update Shared Email On Case`

---

## 1. CCM - Update Case Description and Unread Case Indicator

Source file:
`ccm/force-app/main/default/flows/CCM_Update_Case_Description_and_Unread_Case_Indicator.flow-meta.xml`

### Purpose

- Updates the parent `Case.Description` with the latest email body for a subset of Email-to-Case records.
- Updates `Case.New_Emails_Indicator__c` based on whether any related `EmailMessage` records are unread.

### Trigger

- Object: `EmailMessage`
- Trigger type: `RecordAfterSave`
- Record trigger mode: `CreateAndUpdate`
- Start formula:

```text
AND(
    NOT(ISBLANK({!$Record.ParentId})),
    BEGINS({!$Record.ParentId}, "500"),
    OR(
        ISNEW(),
        ISCHANGED({!$Record.Status})
    )
)
```

This means the flow runs when an `EmailMessage` is linked to a Case and either:

- the `EmailMessage` is newly created, or
- the `EmailMessage.Status` changes.

### Key formulas and variables

- `IsNewRecord`
  - Formula: `ISNEW()`
- `TruncatedEmailBody`
  - If `EmailMessage.TextBody` exceeds 32,000 characters, truncates to 31,950 characters and appends `… [truncated]`
- `UnreadEmailMessage`
  - Boolean variable, default `false`

### Process steps

#### Step 1: Determine whether to update Case Description

Decision: `Update_Case_Description`

Conditions:

- `IsNewRecord = true`
- `$Record.ParentId` starts with `500`

If true, the flow continues to fetch the TCS Request record type and then attempts the case description update.

#### Step 2: Fetch TCS Request Case record type

Lookup: `Get_Case_TCS_Record_Type_ID`

- Object: `RecordType`
- Filters:
  - `SobjectType = 'Case'`
  - `DeveloperName = 'TCS_Request'`

#### Step 3: Update Case Description for eligible Email2Case records

Update: `Update_Case_Description_Field`

Object updated: `Case`

Filters:

- `Id = $Record.ParentId`
- `Origin = 'Email2Case'`
- `IsDiverseyCase__c = true`
- `RecordTypeId != Get_Case_TCS_Record_Type_ID.Id`

Field assignment:

- `Description = TruncatedEmailBody`

Important behavior:

- This update only applies to old cases whose `Origin` is exactly `Email2Case`.
- It excludes TCS Request cases.
- It uses the current `EmailMessage.TextBody`, not a derived or merged transcript.

#### Step 4: Read all EmailMessages on the Case

Lookup: `Get_EmailMessage_Records`

- Object: `EmailMessage`
- Filters:
  - `ParentId = $Record.ParentId`

#### Step 5: Check for unread messages

Loop: `Loop_Email_Message_Records`

Decision inside loop: `Check_Unread_Email_Message`

Condition:

- `Loop_Email_Message_Records.Status = '0'`

If true:

- Assignment `Assign_Unread_Case`
  - `UnreadEmailMessage = true`

#### Step 6: Update unread indicator on Case

Decision: `Check_Unread_Message`

If `UnreadEmailMessage = true`:

- Update `Update_Case_Indicator_True`
  - Input reference: `$Record.Parent`
  - Filter: `New_Emails_Indicator__c = false`
  - Set `New_Emails_Indicator__c = true`

Else:

- Update `Update_Case_Indicator_False`
  - Input reference: `$Record.Parent`
  - Filter: `New_Emails_Indicator__c = true`
  - Set `New_Emails_Indicator__c = false`

### Fault logging

The flow calls Apex action `FlowLogEntry` on faults for:

- reading related `EmailMessage` records
- updating the Case description
- setting unread indicator to true
- setting unread indicator to false

### Fields referenced

`EmailMessage`

- `ParentId`
- `Status`
- `TextBody`
- `ReplyToEmailMessageId`

`Case`

- `Description`
- `Origin`
- `IsDiverseyCase__c`
- `RecordTypeId`
- `New_Emails_Indicator__c`

### Legacy behavior notes

- This flow is tightly coupled to old Email-to-Case because it requires `Case.Origin = 'Email2Case'` before updating description.
- The unread-indicator logic is broader and can still apply to any case-linked `EmailMessage`.

---

## 2. Conga | Close Task After Email is Sent

Source file:
`ccm/force-app/main/default/flows/Conga_Close_Task_After_Email_is_Sent.flow-meta.xml`

### Purpose

Marks a related Task as completed when a Conga-generated email is sent and the Task has a Youreka form attached.

### Trigger

- Object: `EmailMessage`
- Trigger type: `RecordAfterSave`
- Record trigger mode: `Create`

Start conditions:

- `HasAttachment = true`
- `ActivityId` starts with `00T`

Interpretation:

- The flow runs only when an `EmailMessage` is newly created, has attachments, and is linked to a Task activity.

### Process steps

#### Step 1: Update the related Task

Update: `closeRelatedTask`

Object updated: `Task`

Filters:

- `Id = $Record.ActivityId`
- `Form__c IsNull = false`
- `Status = 'Open'`

Field assignments:

- `Description = 'This Task has been automatically completed when the Conga Composer Email was sent'`
- `Status = 'Completed'`

### Fields referenced

`EmailMessage`

- `HasAttachment`
- `ActivityId`

`Task`

- `Id`
- `Form__c`
- `Status`
- `Description`

### Legacy behavior notes

- This is not case-routing logic, but it is email-triggered automation and therefore part of the old model.
- It specifically assumes an email can be linked to a Task through `EmailMessage.ActivityId`.

---

## 3. Update Related Lilleborg Closed Case to Reopen

Source file:
`ccm/force-app/main/default/flows/Update_Related_Lilleborg_Closed_Case_to_Reopen.flow-meta.xml`

### Purpose

Reopens a Lilleborg case when a new inbound email arrives against that case and the case is in one of several statuses.

### Trigger

- Object: `EmailMessage`
- Trigger type: `RecordAfterSave`
- Record trigger mode: `Create`

Start conditions:

- `Incoming = true`
- `ParentId` starts with `500`
- `ParentId IsNull = false`

### Process steps

#### Step 1: Lookup the parent Case

Lookup: `Get_Case_Details`

- Object: `Case`
- Filter:
  - `Id = $Record.ParentId`

#### Step 2: Check record type and status

Decision: `Check_Case_Recordtype`

Rule: `If_Lilleborg_Case`

Condition logic:

```text
1 AND (2 OR 3 OR 4)
```

Conditions:

1. `Get_Case_Details.RecordType.DeveloperName = 'Lilleborg_Case'`
2. `Get_Case_Details.Status = 'Closed'`
3. `Get_Case_Details.Status = 'On Hold'`
4. `Get_Case_Details.Status = 'In Progress'`

If true, the flow updates the case.

#### Step 3: Set case status to Reopen

Update: `Update_Case_Status`

Object updated: `Case`

Filter:

- `Id = $Record.ParentId`

Field assignment:

- `Status = 'Reopen'`

### Fields referenced

`EmailMessage`

- `Incoming`
- `ParentId`

`Case`

- `RecordType.DeveloperName`
- `Status`

### Legacy behavior notes

- The flow name suggests only closed cases, but the actual logic also reopens cases in `On Hold` and `In Progress`.
- This is a narrow, business-unit-specific reopen rule.

---

## 4. Update Shared Email On Case

Source file:
`ccm/force-app/main/default/flows/Update_Shared_Email_On_Case.flow-meta.xml`

### Purpose

This is the most complex legacy flow. It enriches and potentially reroutes case-related email processing after `EmailMessage` creation. Its responsibilities include:

- capturing shared inbox values
- assigning or maintaining custom thread values
- linking related cases by thread
- tracking sender/date
- reopening cases under rules that vary by record type
- invoking AI and translation actions
- marking Conexiom-related emails
- identifying fuzzy duplicates
- setting final case status
- publishing a platform event to split/find/create a case when the existing parent case is incorrect or cannot be reopened

### Trigger

- Object: `EmailMessage`
- Trigger type: `RecordAfterSave`
- Record trigger mode: `Create`
- Execution path: `AsyncAfterCommit`

Start formula:

```text
NOT({!$Setup.ByPass__c.BypassAllFlows__c})
```

So the flow runs for newly created `EmailMessage` records unless the org-level bypass flag is turned on.

### Key formulas, constants, and variables

#### Constants

- `CONEXIOM_KEYWORD = '@conexiom'`
- `LLM_ERROR_RECEIPIENT = 'sadiraju@solenis.com, rbalagani@solenis.com, rthadisetty@solenis.com'`
- `Sallinggroup_Email = 'do_not_reply@sallinggroup.coupahost.com'`
- `CaseStatusNoActionRequired = 'No Action Required'`

#### Important formulas

- `CurrentDateTime = NOW()`
- `Notification_Short_Text = LEFT($Record.Subject, 40)`
- `OneMinuteAgo = NOW() - (1.0 / 1440)`
- `LAST_EMAIL_SENDER_NAME = LEFT($Record.FromAddress, FIND("@", $Record.FromAddress) - 1)`
- `Possible_Duplicates`
  - trims duplicate-case output to 250 chars
- `Shared_Email_Formula`
  - extracts `X-SFDC-Original-RCPT` from `EmailMessage.Headers`
  - reconstructs the value as `local-part@solenis.com`

#### Reopen window formulas from custom metadata

- `ComplaintReopenWindow`
- `EnquiryReopenWindow`
- `FollowUpReopenWindow`
- `LilleborgReopenWindow`
- `OrderReopenWindow`
- `StagingReopenWindow`
- `TCSReopenWindow`

These come from `CCM_Case_Reopen_Window__mdt`.

### High-level process

#### Step 1: Load all case record types

Lookup: `Get_Case_RecordTypes`

- Object: `RecordType`
- Filters:
  - `SobjectType = 'Case'`
  - `DeveloperName` in:
    - `Staging`
    - `TCS_Request`
    - `Orders`
    - `Follow_Up`
    - `Enquiry`
    - `Draft_Case`
    - `Customer_Service`
    - `Lilleborg_Case`

Loop: `Loop_on_Case_RecordType`

Decision: `Check_RecordType_Name`

This loop stores the IDs of those record types into flow variables such as:

- `Staging_RecordTypeId`
- `TCS_RecordTypeId`
- `Orders_RecordTypeId`
- `Follow_Up_RecordTypeId`
- `Enquiry_RecordTypeId`
- `Draft_Case_RecordTypeId`
- `Customer_Service_RecordTypeId`
- `Lilleborg_Case_RecordTypeId`

#### Step 2: Load the related Case

Lookup: `Get_Related_case_Record`

- Object: `Case`
- Filters:
  - `Id = $Record.ParentId`
  - `IsDiverseyCase__c = true`

If this lookup faults, the flow logs via `FlowLogEntry`.

#### Step 3: Decide whether the current parent Case is the correct one

Decision: `Default_Case_is_Correct_Match`

There are two major outcomes:

- Current case is acceptable:
  - case exists, and
  - either `Shared_EmailID__c` is blank, or
  - `Shared_EmailID__c = Shared_Email_Formula`, or
  - the email is outbound (`$Record.Incoming = false`)
- Current case is not acceptable:
  - for inbound, non-cloned messages, the flow can publish a platform event requesting split/find/create behavior

Platform event branch:

- Record create: `Create_Platform_Event`
- Event object: `CCM_Split_Case_Find_or_Create__e`
- Field assignments:
  - `Original_Email_ID__c = $Record.Id`
  - `Reason__c = 'INCORRECT_PARENT'`

#### Step 4: Maintain custom thread linkage

Decision: `Custom_Threading_Blank`

If `Get_Related_case_Record.ThreadId_Custom__c` is blank:

- Assignment: `Add_Threading_VAlue`
  - `Get_Related_case_Record.ThreadId_Custom__c = $Record.ThreadIdentifier`

Decision: `Is_Case_ParentCase_field_blank`

If:

- `Get_Related_case_Record.ParentId` is blank, and
- `Get_Related_case_Record.Parent_To_Other__c = false`

then lookup `Get_Oldest_Threaded_Email`:

- Object: `EmailMessage`
- Filter:
  - `ThreadIdentifier = $Record.ThreadIdentifier`
- Sort:
  - `Case_Number__c` ascending
- First record only

Decision: `Find_oldest_Case_other_than_self`

If:

- an older threaded email exists, and
- `Get_Oldest_Threaded_Email.ParentId != $Record.ParentId`

then:

- Assignment `Assign_Case_ParentCase_field_value`
  - `Get_Related_case_Record.ParentId = Get_Oldest_Threaded_Email.ParentId`

Else:

- Assignment `Assign_case_Parent_to_Other`
  - `Get_Related_case_Record.Parent_To_Other__c = true`

#### Step 5: Capture sender name and datetime

Decision: `Check_Sender_Name_is_Blank_Or_Not`

If `$Record.FromName` is not blank:

- Assignment `Assign_Last_Email_Sender_Name`
  - `Get_Related_case_Record.LastEmailSender__c = $Record.FromName`

Else:

- Assignment `Assign_Last_Email_Sender_Name_Formula`
  - `Get_Related_case_Record.LastEmailSender__c = LAST_EMAIL_SENDER_NAME`

Then:

- Assignment `Assign_Last_Email_Sender_and_DateTime_On_Case`
  - `Get_Related_case_Record.LastEmailDate__c = CurrentDateTime`
  - `Get_Related_case_Record.Automation_Date_Time__c = $Flow.CurrentDateTime`

#### Step 6: Special handling for Salling Group sender

Decision: `Is_sender_from_sallinggroup`

Condition:

- `Get_Related_case_Record.SuppliedEmail = Sallinggroup_Email`

If true:

- Assignment `Change_Case_status_to_No_Action_Required`
  - `Get_Related_case_Record.Status = 'No Action Required'`
  - `Get_Related_case_Record.Automation_Date_Time__c = $Flow.CurrentDateTime`
- Update: `Updated_Case_Status_to_No_Action_Required`

If false:

- proceed to reopen logic

#### Step 7: Reopen logic by record type and age

Decision: `Check_whether_Case_is_Eligible_for_Reopen`

Rule `Eligible_for_Reopen` applies only to inbound emails and then evaluates a combination of:

- record type
- current case status
- days since closed versus metadata-driven reopen windows

Record types evaluated:

- `TCS_Request`
- `Follow_Up`
- `Enquiry`
- `Lilleborg_Case`
- `Draft_Case`
- `Customer_Service`
- `Staging`
- `Orders`

Statuses considered eligible:

- `Pending`
- `No Action Required`
- `Closed` with age inside the record-type-specific reopen window

If eligible:

- Assignment `Assign_Case_Status_as_Reopen`
  - `Get_Related_case_Record.Status = 'Reopen'`
  - `Get_Related_case_Record.Reopen_Reason__c = 'Additional information provided'`
  - `Get_Related_case_Record.Automation_Date_Time__c = $Flow.CurrentDateTime`
- Update: `Update_Related_Case`

Rule `Find_or_Create_Case`

If:

- case is `Closed`, and
- its record type/window combination means it is too old to reopen, and
- `$Record.Incoming = true`, and
- `$Record.Cloned_By_Flow__c = false`

then the flow publishes a platform event:

- Record create: `Create_Platform_Event_record_CCM_Split_Case_Find_or_Create_2`
- Event object: `CCM_Split_Case_Find_or_Create__e`
- Field assignments:
  - `Original_Email_ID__c = $Record.Id`
  - `Reason__c = 'CANNOT_REOPEN'`

#### Step 8: Determine whether shared email/AI enrichment should run

Decision: `Is_Shared_Email_Updated`

Conditions:

- `Get_Related_case_Record.IsSharedEmailUpdated__c = false`
- `Get_Related_case_Record.RecordTypeId = Staging_RecordTypeId`
- `$Record.Incoming = true`

If true, the flow enters the AI branch.

If false, it skips ahead to the Conexiom/final update handling.

#### Step 9: LLM rate-limit control

Lookup: `Get_LLM_Logs`

- Object: `LLM_Log__c`
- Filter:
  - `CreatedDate >= OneMinuteAgo`

Loop: `Loop_On_LLM_Logs`

- increments `LLMLogsCount`

Decision: `Check_LLM_Logs_Count_Under_Limit`

If `LLMLogsCount <= 480`:

- continue with AI branch

Else:

- Action: `Send_Email_when_LLM_Limit_Exceeded`
  - recipients: `LLM_ERROR_RECEIPIENT`
  - subject: `Rate Limit Exceeded for LLM request`
  - sends an operational alert email to admins

#### Step 10: Fuzzy duplicate, sentiment, and language actions

Decision: `Is_Subject_and_Description_Available`

If both are present on the Case:

- Action: `Invoke_Fuzzy_Duplicate_Logic`
  - Apex action: `FuzzyDuplicateCaseFinder`
  - Inputs:
    - `caseId = Get_Related_case_Record.Id`
    - `subject = Get_Related_case_Record.Subject`
    - `suppliedEmail = Get_Related_case_Record.SuppliedEmail`
    - `threshold = $Label.Diversey_Duplicate_Thresold`

Then:

- Assignment `Add_Sentiment_LLM_Logs`
- Action `Get_sentiment`
  - Prompt action: `Analyze_Sentiment`
  - Input: `Get_Related_case_Record`

Then:

- Assignment `Add_Language_LLM_Logs`
- Action `Get_Language`
  - Prompt action: `Email_To_case_Language_Detection`
  - Input: `Get_Related_case_Record`

Assignment:

- `Language = Get_Language.promptResponse`

Decision: `Check_Language_is_English`

If language is not blank and equals `English`:

- continue

Else:

- Action `Invoke_1440_Translation_Studio`
  - Apex action: `transl8__TranslateSObjects`
  - Input: `newRecord = Get_Related_case_Record`

#### Step 11: Conexiom detection

Decision: `Is_Sent_To_Conexiom`

Condition:

- `$Record.ToAddress` contains `@conexiom`

If true:

- Assignment `Assign_sent_to_conexiom_to_case`
  - sets flag variable/field path toward `Sent_to_Conexiom__c`

There is also a separate decision `Check_Is_Sent_To_Conexiom` that checks:

- `$Record.ToAddress` contains `@conexiom`
- `Get_Related_case_Record.Sent_to_Conexiom__c = false`

If true:

- Assignment `Copy_1_of_Assign_sent_to_conexiom_to_case`
  - `Get_Related_case_Record.Sent_to_Conexiom__c = true`

#### Step 12: Assign case enrichment fields

Assignment: `Assign_data_to_Related_Case_Diversey`

Field assignments include:

- `Get_Related_case_Record.Shared_EmailID__c = Shared_Email_Formula`
- `Get_Related_case_Record.Inst_Notification_Short_Text__c = Notification_Short_Text`
- `Get_Related_case_Record.IsSharedEmailUpdated__c = true`
- `Get_Related_case_Record.Eligible_for_ECC__c = true`
- `Get_Related_case_Record.Sentiment__c = Get_sentiment.promptResponse`
- `Get_Related_case_Record.Language__c = Language`
- `Get_Related_case_Record.VIP__c = VIP`
- `Get_Related_case_Record.Sent_to_Conexiom__c = Sent_to_conexiom_flag`
- `Get_Related_case_Record.Possible_Duplicates__c = Possible_Duplicates`

There is also a simpler default assignment path `Assign_Default_Values` that sets:

- `RecordTypeId = Get_Enquiry_RecordType.Id`
- `Shared_EmailID__c = Shared_Email_Formula`
- `Inst_Notification_Short_Text__c = Notification_Short_Text`
- `Automation_Date_Time__c = $Flow.CurrentDateTime`

#### Step 13: Determine final status

Action: `Set_Case_Staus`

- Apex action: `CaseStatusFlowService`
- Input:
  - `caseId = Get_Related_case_Record`

Decision: `Check_For_Suitable_Case_Status`

If the returned status equals `No Action Required`:

- Assignment `Assign_Case_Status`
  - `Get_Related_case_Record.Status = CaseStatusNoActionRequired`
  - `Get_Related_case_Record.RecordTypeId = Enquiry_RecordTypeId`
  - `Get_Related_case_Record.Automation_Date_Time__c = $Flow.CurrentDateTime`
- Update: `Update_Case_Status`

Else:

- Subflow: `Invoke_ECC_And_Prompt_Template`
  - Flow name: `Run_the_AI_logic_to_populate_data_on_Case`
  - Inputs:
    - `DiverseyCase = Get_Related_case_Record`
    - `EmailMessage = $Record`
    - `IsIncoming = $Record.Incoming`
    - `LLM_Log_List = LLM_Log_List`

### Update elements in this flow

The flow contains the following Case updates:

- `Update_Case_record_with_default_Values`
- `Update_Case_Status`
- `Update_Last_Sender_and_Conexiom`
- `Update_Related_Case`
- `Updated_Case_Status_to_No_Action_Required`

These all use the in-memory `Get_Related_case_Record` after various assignments.

### Action calls in this flow

- `FlowLogEntry`
  - multiple fault-log variants
- `Analyze_Sentiment`
  - prompt response generation
- `Email_To_case_Language_Detection`
  - prompt response generation
- `transl8__TranslateSObjects`
  - translation
- `FuzzyDuplicateCaseFinder`
  - duplicate case analysis
- `CaseStatusFlowService`
  - final status evaluation
- `emailSimple`
  - admin alert when LLM rate threshold is exceeded

### Event-driven branching in this flow

The flow can publish `CCM_Split_Case_Find_or_Create__e` in two situations:

- `INCORRECT_PARENT`
  - when the current case is not the correct parent for the inbound email
- `CANNOT_REOPEN`
  - when the current case is closed and outside the reopen window

### Fields referenced most heavily

`EmailMessage`

- `ParentId`
- `Incoming`
- `Headers`
- `ThreadIdentifier`
- `FromName`
- `FromAddress`
- `ToAddress`
- `Subject`
- `Cloned_By_Flow__c`
- `Id`

`Case`

- `IsDiverseyCase__c`
- `Shared_EmailID__c`
- `ThreadId_Custom__c`
- `ParentId`
- `Parent_To_Other__c`
- `LastEmailSender__c`
- `LastEmailDate__c`
- `Automation_Date_Time__c`
- `SuppliedEmail`
- `Status`
- `Reopen_Reason__c`
- `RecordTypeId`
- `Days_Since_Closed__c`
- `Description`
- `Subject`
- `IsSharedEmailUpdated__c`
- `Inst_Notification_Short_Text__c`
- `Eligible_for_ECC__c`
- `Sentiment__c`
- `Language__c`
- `VIP__c`
- `Sent_to_Conexiom__c`
- `Possible_Duplicates__c`

### Legacy behavior notes

- This flow is a central orchestration layer in the old solution, not a small helper.
- It depends on standard `EmailMessage.ThreadIdentifier`, `Headers`, and the old Email-to-Case email record shape.
- It mixes routing correction, enrichment, reopen logic, AI invocation, and status management in one place.
- It contains important side effects that may need to be replaced explicitly in the new Apex email service design if users still rely on them.

---

## Overall Legacy Architecture Notes

The old model used standard Email-to-Case for both send and receive, then relied on `EmailMessage`-triggered flows to perform downstream behavior such as:

- case description synchronization
- unread email indicator maintenance
- task completion
- specialized reopen logic
- thread-based case linking
- shared inbox parsing
- AI enrichment and translation
- duplicate case hints
- event-based split/find/create routing

These flows collectively represent business logic that lived after Salesforce created the `EmailMessage` and linked it to a Case or Task. That is materially different from the new target-state approach, where inbound handling is expected to be determined inside the Apex email service pipeline itself.
