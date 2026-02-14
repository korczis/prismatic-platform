+++
title = "GitHub OSINT"
weight = 65
[extra]
category = "global"
type = "code"
module = "GithubOsint"
description = "Source code intelligence - leaked secrets, exposed configs, and developer profiling"
has_api = true
url = "https://github.com"
rate_limit = "5,000 req/hour (authenticated)"
capabilities = ["Secret Detection", "Code Search", "Developer Profiling", "Repository Analysis", "Commit History", "Organization Mapping"]
+++

## Overview

GitHub is the world's largest source code hosting platform with over 100 million repositories. For [OSINT](@/glossary/osint.md), GitHub is an invaluable source for discovering leaked credentials, exposed configuration files, developer identity mapping, technology stack identification, and organizational intelligence. The GitHub API and search functionality enable systematic collection of code intelligence.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Leaked Secrets** | API keys, passwords, tokens in code |
| **Configuration Files** | Exposed .env, config, infrastructure files |
| **Developer Profiles** | Names, emails, organizations, contributions |
| **Repository Metadata** | Languages, dependencies, activity patterns |
| **Commit History** | Code changes, authorship, timestamps |
| **Organization Data** | Members, teams, public repositories |

## Use Cases

### Secret Detection
- Scan repositories for exposed API keys and credentials
- Monitor organizations for new secret leaks
- Detect exposed cloud infrastructure configurations
- Identify leaked database connection strings

### Developer Intelligence
- Map developers to organizations and projects
- Identify technology expertise through contributions
- Track developer activity patterns
- Build organization membership graphs

### Technology Assessment
- Identify technology stacks from repository analysis
- Discover dependencies and supply chain components
- Assess code quality and security practices
- Monitor open-source component usage

## Search Operators

```bash
# Find AWS keys
AKIA filename:.env org:target-org

# Find database passwords
password filename:config org:target-org

# Exposed Kubernetes configs
kind:Secret filename:*.yaml org:target-org

# Private keys
"BEGIN RSA PRIVATE KEY" org:target-org
```

## Integration

```elixir
# Search for leaked secrets
{:ok, results} = GithubOsint.search_secrets("example.com")

# Profile developer
{:ok, profile} = GithubOsint.developer_profile("username")

# Organization mapping
{:ok, org} = GithubOsint.org_intelligence("example-org")

# Repository security audit
{:ok, audit} = GithubOsint.audit_repository("owner/repo")
```

## Related Sources

- [Intelligence X](/osint/intelx/) - Code leak search engine
- [DeHashed](/osint/dehashed/) - Credential breach data
- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach notifications
- [Hunter.io](/osint/hunter-io/) - Email discovery
- [SpiderFoot](/osint/spiderfoot/) - Automated OSINT collection
