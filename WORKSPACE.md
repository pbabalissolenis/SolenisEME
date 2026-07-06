# Workspace: SFDX / Azure DevOps (live codebase)

This folder holds the **authoritative Salesforce source** for the Email Service solution.

## Three-tool workflow

| Tool | Folder | Purpose |
|------|--------|---------|
| **Cursor AI** | `/Users/pbabalis/Documents/WorkspaceCURSORProjects/SolenisEME` | AI planning — **applies code changes here** |
| **SFDX + ADO (this folder)** | `/Users/pbabalis/Documents/WorkspaceSFDXProjects/SolenisEmailService` | Live metadata, deploy, ADO git |
| **GitHub Copilot** | `/Users/pbabalis/Documents/WorkspaceGitHubProjects/SolenisEmailService` | VS Code + Solenis Copilot |

| Reference (read-only) | `/Users/pbabalis/Documents/Solenis/Solenis-EmailService/ccm` |

## Primary remote (ADO)

```bash
git remote add ado https://dev.azure.com/<ORG>/<PROJECT>/_git/Solenis-EmailService
git push -u ado main
```

## Daily workflow

```bash
cd /Users/pbabalis/Documents/WorkspaceSFDXProjects/SolenisEmailService

sf org login web --alias sf980 --set-default
sf project deploy start --manifest manifest/package.xml --target-org sf980

git pull ado main
# ... changes (from Cursor or manual) ...
git add .
git commit -m "Your message"
git push ado main
```

## Sync from GitHub Copilot workspace

```bash
git pull github main
git push ado main
```

## Open in VS Code (SFDX only — not Copilot primary)

```bash
code /Users/pbabalis/Documents/WorkspaceSFDXProjects/SolenisEmailService
```

For **GitHub Copilot**, open `WorkspaceGitHubProjects/SolenisEmailService` instead.
