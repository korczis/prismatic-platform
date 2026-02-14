+++
title = "DeHashed"
weight = 47
[extra]
category = "global"
type = "breach"
module = "DeHashed"
description = "Breach data search engine with credential intelligence"
has_api = true
url = "https://dehashed.com"
rate_limit = "API key required, plan-dependent"
capabilities = ["Breach Search", "Credential Monitoring", "Email Intelligence", "Username Search", "Password Exposure", "Domain Monitoring"]
+++

## Overview

DeHashed is a data breach search engine that enables security professionals to search across billions of records from known data breaches. It indexes leaked credentials, personal information, and associated metadata, providing a critical tool for organizations assessing their exposure from data breaches. DeHashed is used for legitimate security purposes including credential monitoring, [incident response](@/glossary/incident-response.md), and security awareness.

## Data Available

| Data Type | Description |
|-----------|-------------|
| **Email Addresses** | Leaked emails with source breach identification |
| **Passwords** | Exposed passwords (hashed and cleartext) |
| **Usernames** | Account names across breached platforms |
| **IP Addresses** | IPs associated with breached accounts |
| **Phone Numbers** | Exposed phone numbers from breaches |
| **Names/Addresses** | Personal data from comprehensive breaches |

## Use Cases

### Credential Security Assessment
- Check if employee credentials appear in known breaches
- Identify password reuse patterns across services
- Assess organizational exposure from third-party breaches
- Drive security awareness training with real exposure data

### Incident Response
- Quickly determine if a breach affects your users
- Scope the extent of credential compromise
- Identify which services and accounts are at risk
- Support notification and remediation efforts

### Threat Intelligence
- Monitor for new breaches affecting your domain
- Track credential markets and leak sites
- Identify threat actors trading in stolen data
- Correlate breach data with other threat indicators

## Search Operators

```bash
# Search by email domain
email:@example.com

# Search by username
username:admin

# Search by IP address
ip_address:192.168.1.1

# Search by name
name:"John Smith"

# Search by hashed password
hashed_password:***REMOVED***
```

## Integration

```elixir
# Search for breached credentials
{:ok, results} = DeHashed.search("email:@example.com")

# Check specific email
{:ok, breaches} = DeHashed.check("user@example.com")

# Monitor domain for new breaches
{:ok, monitor} = DeHashed.monitor("example.com")

# Bulk credential check
{:ok, report} = DeHashed.bulk_check(email_list)
```

## Related Sources

- [Have I Been Pwned](/osint/haveibeenpwned/) - Breach notification service
- [Intelligence X](/osint/intelx/) - Dark web and leak search engine
- [Hunter.io](/osint/hunter-io/) - Email discovery and verification
- [SpiderFoot](/osint/spiderfoot/) - Automated OSINT with breach modules
- [VirusTotal](/osint/virustotal/) - Threat correlation
