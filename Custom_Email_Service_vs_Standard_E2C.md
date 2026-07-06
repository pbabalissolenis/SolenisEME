# Custom Apex Email Service vs Standard Email-to-Case

## Executive Summary

The custom Apex Email Service solution provides a purpose-built, metadata-driven email processing pipeline that addresses the well-known limitations of Salesforce's out-of-the-box Email-to-Case. The architecture delivers superior deduplication, intelligent threading, AI-powered categorization, loop prevention, and multi-address routing — all of which are either absent or severely limited in the standard offering.

---

## 1. Deduplication & Duplicate Prevention

**Standard Email-to-Case:** Has no built-in mechanism to detect or prevent duplicate email processing. If the same email is delivered twice (common with forwarding rules, retries, or multi-recipient routing), two separate Cases or EmailMessages are created with no way to reconcile them.

**Custom Solution:** Implements a two-tier deduplication strategy via `DedupeService` and `InboundEmailReceiptService`:

- **Primary key:** RFC-compliant Message-ID header extraction and normalization.
- **Fallback fingerprint:** SHA-256 hash of sender address, normalized subject, and body hash — ensuring deduplication even when Message-ID is missing or malformed.
- **Distributed lock:** Uses the `InboundEmailReceipt__c` custom object with an External ID field, which leverages the database uniqueness constraint as a concurrency-safe lock to prevent race conditions when two identical emails arrive simultaneously.

This eliminates duplicate Cases entirely — a problem that plagues nearly every standard E2C deployment at scale.

---

## 2. Email Threading & Case Matching

**Standard Email-to-Case:** Relies on a proprietary thread token (e.g., `ref:_00D...:_500...:_ref`) injected into the email body or subject. If a customer's email client strips this token, or if the customer starts a reply from an old email, threading breaks and a new Case is created. There is no fallback logic.

**Custom Solution:** The `ThreadingService` implements proper RFC 5322 threading:

- **Primary:** Traces email chains via `In-Reply-To` and `References` headers — the industry-standard approach used by Gmail, Outlook, and all modern mail clients.
- **Secondary:** Normalizes subjects by stripping `Re:`, `Fw:`, `Fwd:` prefixes and Salesforce thread tokens, then matches against a configurable time window (default: 30 days) using a combination of sender, subject key, and Email Service Address.
- **Reopen logic:** Automatically reopens recently-closed Cases (configurable window, default: 3 days) instead of creating duplicates when a customer replies to a resolved thread.

This means threading works reliably even when customers compose fresh emails about the same topic, forward from external chains, or use email clients that don't preserve thread tokens.

---

## 3. Pre-Filtering & Loop Prevention

**Standard Email-to-Case:** Offers minimal filtering. Bounce-backs, out-of-office replies, and auto-generated notifications all create Cases. Email loops between Salesforce and external mail servers are a known and dangerous failure mode that can consume an entire org's daily email limit in minutes.

**Custom Solution:** The `PrefilterService` provides comprehensive protection:

- **Bounce/auto-reply detection:** Filters emails from `mailer-daemon`, `postmaster`, and messages with subjects containing `out of office`, `auto-reply`, `automatic reply`, `vacation`, `undeliverable`.
- **Loop prevention:** Detects Salesforce's own outbound email headers (configurable via `IgnoreIfHeaderExists__c`) and body tokens (`ref:_00D`, `ref:_500`, `:_ref`) to identify emails that originated from the org.
- **Internal user suppression:** Optionally ignores emails sent by active Salesforce users (via `IgnoreIfFromIsActiveUser__c`) to prevent internal correspondence from generating Cases.

All filter criteria are metadata-driven and can be adjusted without code deployment.

---

## 4. AI-Powered Email Categorization

**Standard Email-to-Case:** No built-in categorization. Emails arrive as undifferentiated Cases. Any routing or prioritization based on email content requires manual triage or custom automation built separately.

**Custom Solution:** The `CategoryService` integrates with **Einstein Prompt Builder** to automatically classify each inbound email into categories:

- **Order** — purchase-related inquiries
- **FollowUp** — continuation of a prior conversation
- **Complaint** — negative sentiment or issue escalation
- **Enquiry** — general questions

Categories are written to the `Mail_Category__c` field on the Case, enabling downstream automation (assignment rules, escalation, SLA differentiation) to act on email intent immediately. The service degrades gracefully — if the LLM is unavailable, it defaults to "Enquiry" and never blocks email processing.

---

## 5. Multi-Address (Multi-ESA) Routing

**Standard Email-to-Case:** Supports multiple routing addresses, but each address maps to a fixed configuration. There is no native concept of a single email being relevant to multiple service addresses, and no parent-child Case relationship based on routing.

**Custom Solution:** The `EsaMatcherService` and `CaseRouterService` together handle multi-address scenarios:

- Matches the email's `To`, `Cc`, and optionally extracted header addresses (e.g., `X-Original-To`, `Delivered-To`) against all configured Email Service Addresses.
- When an email matches multiple ESAs, the router creates a parent Case for the primary match and child Cases for additional matches, preserving a clear audit trail.
- Header-based ESA matching is configurable and supports custom header allowlists — critical for environments where emails pass through forwarding layers or gateways that rewrite the envelope recipient.

---

## 6. Attachment Handling

**Standard Email-to-Case:** Saves attachments using the legacy Attachment object (or ContentDocument in newer configurations), but offers no control over file linking, naming, or organization.

**Custom Solution:** The `AttachmentService` converts all binary and text attachments to Salesforce Files (ContentVersion/ContentDocument) and links them to both the Case and the EmailMessage record. This ensures attachments are:

- Visible in the Case file list and the email detail view.
- Governed by standard Salesforce file sharing and storage policies.
- Not orphaned if the EmailMessage is later deleted.

---

## 7. Metadata-Driven Configuration

**Standard Email-to-Case:** Configuration is done through Setup UI screens with limited options. Changes to routing behavior often require modifying process builders, flows, or Apex triggers separately.

**Custom Solution:** All behavioral parameters are centralized in the `InboundEmailConfig__mdt` custom metadata type:

| Parameter | Purpose | Default |
|---|---|---|
| `ClosedRecentDays__c` | Window for reopening closed Cases | 3 days |
| `FallbackMatchWindowDays__c` | Subject-based threading lookback | 30 days |
| `IgnoreIfFromIsActiveUser__c` | Suppress internal user emails | true |
| `IgnoreIfHeaderExists__c` | Headers indicating Salesforce-origin emails | (configured) |
| `IgnoreIfBodyContains__c` | Body tokens for loop detection | ref:_00D, ref:_500 |
| `IgnoreFromContains__c` | Blocked sender patterns | mailer-daemon, postmaster |
| `IgnoreSubjectContains__c` | Blocked subject patterns | out of office, auto-reply |
| `EnableHeaderEsaMatching__c` | Toggle header-based ESA matching | true |
| `HeaderAllowlist__c` | Headers to extract ESA addresses from | Delivered-To, X-Original-To |

Because custom metadata is deployable via change sets, packages, and CI/CD pipelines, configuration changes follow the same governance as code — versioned, reviewable, and environment-promotable.

---

## 8. Observability & Debugging

**Standard Email-to-Case:** When an email doesn't create a Case or routes incorrectly, troubleshooting is extremely difficult. There are no logs of the decision-making process, and the only recourse is debug logs (which must be enabled proactively) or trial-and-error.

**Custom Solution:** The `LogInboundEmailService` class provides a dedicated debug mode that:

- Logs the complete email dump: all headers, body variants (plain text and HTML), and attachment metadata.
- Auto-replies to the sender with the full analysis, enabling remote troubleshooting without org access.

Additionally, the `InboundEmailReceipt__c` records serve as a permanent audit trail of every email processed, including the fingerprint used and the resulting Case ID.

---

## 9. Extensibility

**Standard Email-to-Case:** Extending the out-of-the-box behavior requires layering additional automation (flows, process builders, triggers) on top of the Case or EmailMessage objects — often leading to order-of-execution issues and difficult-to-maintain logic.

**Custom Solution:** The pipeline architecture (parse → filter → dedupe → match ESA → thread → categorize → route → attach → create message) is modular by design. Each service class has a single responsibility, making it straightforward to:

- Add new filter criteria without touching routing logic.
- Swap the categorization engine (e.g., replace Einstein with a different LLM or rules engine).
- Insert new pipeline steps (e.g., sentiment scoring, SLA tagging, language detection).
- Unit test each service in isolation.

---

## Summary Comparison

| Capability | Standard Email-to-Case | Custom Apex Email Service |
|---|---|---|
| Deduplication | None | Message-ID + SHA-256 fingerprint with distributed lock |
| Threading | Proprietary token only | RFC 5322 headers + subject normalization + time-window fallback |
| Loop prevention | Minimal | Header, body, and sender-based filtering |
| Auto-reply/bounce filtering | Limited | Comprehensive, metadata-configurable |
| AI categorization | None | Einstein LLM with graceful fallback |
| Multi-ESA routing | Basic | Header-aware, parent-child Case creation |
| Attachment handling | Basic | Files linked to Case + EmailMessage |
| Configuration | Setup UI | Custom Metadata (deployable, versionable) |
| Debugging | Debug logs only | Dedicated log handler + receipt audit trail |
| Extensibility | Bolt-on automation | Modular pipeline architecture |
