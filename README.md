# Solenis Email Service (CCM)

Salesforce DX source for the custom inbound email / Case Management solution.

## Source org

| Property | Value |
|----------|-------|
| CLI alias | `sf980` |
| Username | `pbabalis980@agentforce.com` |

```bash
sf org login web --alias sf980 --set-default
```

## Solution components

- **Email Services:** `EmailToCase`, `Inbound_Email_Service`
- **Apex:** `InboundEmailService` and related services (routing, parsing, threading, dedupe)
- **Flows:** Case description updates, shared email, reopen logic
- **Objects:** `InboundEmailReceipt__c`, `InboundEmailConfig__mdt`, `CaseTeamCountryQueueMapping__mdt`
- **Custom Metadata:** routing mappings, `InboundEmailConfig.Default`
- **Permission Set:** `Email_To_Case_Artifacts`

Manifest: `manifest/package.xml`

## Retrieve / deploy

```bash
sf project retrieve start --manifest manifest/package.xml --target-org sf980
sf project deploy start --manifest manifest/package.xml --target-org <alias> --test-level RunLocalTests
```

## Remotes

This repo is published to two remotes:

| Remote | Purpose |
|--------|---------|
| `github` | Solenis GitHub — daily development with Copilot |
| `ado` | Azure DevOps — client delivery / pipeline |

```bash
# Push to both after commits
git push github main
git push ado main
```

## Documentation

- `Legacy_Flows_Process_Document.md` — legacy flow process notes
- `Custom_Email_Service_vs_Standard_E2C.md` — custom vs standard Email-to-Case
