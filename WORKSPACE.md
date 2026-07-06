# Workspace: SFDX / Azure DevOps development

This folder is the **active development workspace** for Salesforce DX work and Azure DevOps delivery.

| Role | Path |
|------|------|
| **Active SFDX + ADO dev** | `/Users/pbabalis/Documents/WorkspaceSFDXProjects/SolenisEmailService` |
| **Active GitHub Copilot dev** | `/Users/pbabalis/Documents/WorkspaceGitHubProjects/SolenisEmailService` |
| **Reference only (do not edit)** | `/Users/pbabalis/Documents/Solenis/Solenis-EmailService/ccm` |

## Primary remote

```bash
git remote add ado https://dev.azure.com/<ORG>/<PROJECT>/_git/Solenis-EmailService
git push -u ado main
```

## Daily workflow

```bash
cd /Users/pbabalis/Documents/WorkspaceSFDXProjects/SolenisEmailService

# Salesforce CLI
sf org login web --alias sf980 --set-default
sf project deploy start --manifest manifest/package.xml --target-org sf980

# Git
git pull ado main
# ... make changes ...
git add .
git commit -m "Your message"
git push ado main
```

## Sync from GitHub workspace

After Copilot work in `WorkspaceGitHubProjects`, pull via ADO or GitHub:

```bash
git pull github main   # if github remote is added
# or wait for ADO sync if both remotes are pushed
```

## Open in VS Code

```bash
code /Users/pbabalis/Documents/WorkspaceSFDXProjects/SolenisEmailService
```
