
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/google-hacking`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /google-hacking - Command Specification

**Command**: `/google-hacking` **Agent**: `osint-intelligence-operative` **Category**: intelligence
**Priority**: high

## Description

Advanced Google Hacking (Google Dorking) for comprehensive OSINT operations

## Command Specification

`command-spec yaml command-spec: id: "google-hacking" name: "/google-hacking" version: "1.0.0" agent: "osint-engines-specialist" invocation: prefix: "/" argument_hint: "[target] [operation-type] [intensity]" model: "claude-opus-4.5" tools: [Task, WebFetch, Bash, Read, Write] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" - name: "arg3" position: 3 required: false type: "string" metadata: category: "intelligence" priority: "high" source: ".claude/commands/google-hacking.md" migrated_at: "2025-11-13T21:04:47.460419Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **osint-engines-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional) - **$3** (arg3): (optional)

## Usage Examples

```bash
/google-hacking "acme-corp.com" corporate-intelligence standard

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

```bash
/google-hacking "john.doe@company.com" personal-intelligence comprehensive
```

```bash
/google-hacking "12345678" czech-osint-specialized standard
```

## Original Documentation

# 🔍 Google Hacking - Advanced OSINT Search Operations

| Attribute | Value | |-----------|-------| | **Classification** | SECRET | | **Operational
Authority** | Google Hacking Specialist | | **Mission Type** | Advanced Search Engine Intelligence
Exploitation | | **Operational Security** | MAXIMUM STEALTH |

Execute sophisticated Google Hacking operations for comprehensive intelligence gathering through
advanced search techniques.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Target** | $1 | | **Operation Type** | $2 (default:
reconnaissance) | | **Intensity Level** | $3 (default: standard) | | **OPSEC Level** | MAXIMUM |

## Google Hacking Operations

Initiating Google Hacking operation against target: **$1** with operation type:
**${2:-reconnaissance}** at intensity: **${3:-standard}**

### Operation Types

#### Reconnaissance (Default) - **Basic Intelligence**: Site enumeration, technology identification
- **Surface Area Mapping**: Public interfaces, login portals, admin panels - **Information
Disclosure**: Exposed documents, configuration files - **Employee Intelligence**: Staff
identification, social media discovery - **Duration**: 30-60 minutes

#### Corporate Intelligence - **Financial Intelligence**: Annual reports, financial documents, SEC
filings - **Organizational Structure**: Employee directories, org charts, partnerships - **Business
Intelligence**: Contracts, tenders, acquisitions, competitors - **Technology Stack**:
Infrastructure, software, security implementations - **Duration**: 60-120 minutes

#### Personal Intelligence - **Identity Verification**: Name variations, aliases, biographical
information - **Social Media Enumeration**: Cross-platform profile discovery - **Professional
Background**: Employment history, skills, certifications - **Personal Interests**: Hobbies,
activities, travel patterns, preferences - **Duration**: 45-90 minutes

#### Vulnerability Assessment - **Information Disclosure**: Sensitive documents, credentials,
internal data - **System Exposure**: Database access, admin interfaces, backup files -
**Configuration Analysis**: Server configs, API keys, environment variables - **Attack Surface
Mapping**: Entry points, authentication bypass opportunities - **Duration**: 90-180 minutes

#### Czech OSINT Specialized - **Business Registry**: Justice.cz, ARES.gov.cz company intelligence -
**Government Intelligence**: Public contracts, political connections - **Real Estate Intelligence**:
Property ownership, rental listings - **Social Intelligence**: Czech social networks, professional
platforms - **Duration**: 60-150 minutes

### Advanced Google Dorking Arsenal

#### Information Disclosure Queries

```
High-Value Intelligence Discovery:
├── Confidential Documents
│   ├── filetype:pdf site:{target} confidential
│   ├── filetype:doc site:{target} (password | secret | private)
│   ├── site:{target} "not for distribution" OR "internal use only"
│   └── site:{target} filetype:xls (budget | salary | financial)
├── Configuration Files
│   ├── site:{target} filetype:conf OR filetype:config
│   ├── site:{target} filetype:env OR filetype:ini
│   ├── site:{target} "database" (username | password)
│   └── site:{target} filetype:txt (password | login | credential)
├── Backup Files
│   ├── site:{target} filetype:bak OR filetype:backup
│   ├── site:{target} intitle:"Index of" backup
│   ├── site:{target} filetype:sql "INSERT INTO"
│   └── site:{target} filetype:old OR filetype:orig
└── Internal Communications
    ├── site:{target} "internal memo" OR "staff only"
    ├── site:{target} filetype:msg OR filetype:eml
    ├── site:{target} "meeting minutes" filetype:doc
    └── site:{target} "project plan" filetype:pdf
```

#### Administrative Interface Discovery

```
Admin Portal and System Access Discovery:
├── Administrative Panels
│   ├── site:{target} inurl:admin
│   ├── site:{target} intitle:"Admin Panel" OR intitle:"Administration"
│   ├── site:{target} inurl:wp-admin OR inurl:administrator
│   └── site:{target} "admin login" OR "administrative access"
├── Database Interfaces
│   ├── site:{target} intext:"phpMyAdmin" OR inurl:phpmyadmin
│   ├── site:{target} "MySQL" (admin | interface)
│   ├── site:{target} "database management" OR "db admin"
│   └── site:{target} inurl:"database" OR inurl:"db"
├── System Monitoring
│   ├── site:{target} inurl:monitor OR inurl:status
│   ├── site:{target} "system status" OR "server status"
│   ├── site:{target} inurl:grafana OR inurl:kibana
│   └── site:{target} "nagios" OR "zabbix"
└── Development Interfaces
    ├── site:{target} inurl:jenkins OR inurl:ci
    ├── site:{target} "development" (portal | interface)
    ├── site:{target} inurl:git OR inurl:svn
    └── site:{target} "staging" OR "test" environment
```

#### Social Intelligence Gathering

```
Human Intelligence and Social Reconnaissance:
├── Employee Discovery
│   ├── site:linkedin.com "{company_name}" employee
│   ├── "{company_name}" (employee | staff) directory
│   ├── site:{target} "team" OR "about us" OR "our people"
│   └── "{company_name}" org chart filetype:pdf
├── Personal Information
│   ├── "{person_name}" site:{target} (email | phone | contact)
│   ├── "{person_name}" (address | location | office)
│   ├── "{email}" -site:linkedin.com -site:facebook.com
│   └── "{phone}" (contact | about | info)
├── Social Media Cross-Reference
│   ├── site:facebook.com "{person_name}" "{company}"
│   ├── site:twitter.com "{person_name}" location:"{city}"
│   ├── site:instagram.com "{username}"
│   └── "{person_name}" (wedding | married | family)
└── Professional Networks
    ├── site:github.com "{username}" OR "{email}"
    ├── site:stackoverflow.com "{username}"
    ├── "{person_name}" (certification | training | conference)
    └── "{person_name}" (speaker | presentation | talk)
```

#### Czech Republic Specialized Queries

```
Czech OSINT Intelligence Operations:
├── Business Intelligence
│   ├── site:justice.cz "{company_name}" OR "{ico}"
│   ├── site:ares.gov.cz IČO:{ico}
│   ├── site:gov.cz "{company_name}" smlouva filetype:pdf
│   └── "{company_name}" site:cz (jednatel | ředitel | majitel)
├── Government Connections
│   ├── site:gov.cz "{person}" OR "{company}" tender
│   ├── site:muni.cz "{name}" zastupitel
│   ├── site:cz "{name}" (starosta | primátor | radní)
│   └── "{company}" site:gov.cz dotace filetype:pdf
├── Real Estate Intelligence
│   ├── site:sreality.cz "{person}" OR "{phone}" OR "{email}"
│   ├── site:realitymix.cz kontakt:"{phone}"
│   ├── "{person}" site:cz (byt | dům | nemovitost)
│   └── site:cz "{address}" vlastník
├── Social and Professional
│   ├── site:jobs.cz "{person}" OR "{email}"
│   ├── site:lide.cz "{person}" Praha OR Brno
│   ├── site:spoluzaci.cz "{person}" škola
│   └── "{person}" site:cz (telefon | email | adresa)
└── Financial Intelligence
    ├── site:justice.cz "{company}" účetní filetype:pdf
    ├── site:pse.cz "{company}" akcie
    ├── "{company}" site:cz výroční zpráva filetype:pdf
    └── site:transparentniucty.cz "{person}" OR "{party}"
```

### Advanced Techniques

#### Dorking Chain Analysis

```
Progressive Intelligence Building:
├── Phase 1: Initial Discovery
│   ├── Basic site enumeration (site:{target})
│   ├── Technology identification (site:{target} "powered by")
│   ├── Employee discovery (site:linkedin.com "{company}")
│   └── Contact information (site:{target} contact)
├── Phase 2: Deep Enumeration
│   ├── Subdomain discovery (site:*.{target})
│   ├── Directory enumeration (site:{target} intitle:"Index of")
│   ├── File type analysis (site:{target} filetype:pdf)
│   └── Social media expansion (discovered names → social platforms)
├── Phase 3: Sensitive Data Discovery
│   ├── Configuration files (site:{target} filetype:conf)
│   ├── Database exposure (site:{target} "MySQL Error")
│   ├── Backup file discovery (site:{target} filetype:bak)
│   └── Administrative interfaces (site:{target} inurl:admin)
└── Phase 4: Cross-Correlation
    ├── Employee social media profiles
    ├── Personal information correlation
    ├── Network relationship mapping
    └── Attack surface consolidation
```

#### Temporal Intelligence Gathering

```
Historical and Time-Based Intelligence:
├── Historical Data
│   ├── cache:{target} (Google cached versions)
│   ├── Wayback Machine integration
│   ├── Historical employee data
│   └── Past security incidents
├── Time-Specific Searches
│   ├── "{target}" after:2020 before:2024
│   ├── Recent changes and updates
│   ├── Timeline reconstruction
│   └── Evolution analysis
└── Seasonal Intelligence
    ├── Annual report patterns
    ├── Financial reporting cycles
    ├── Employee activity patterns
    └── Security incident timing
```

### Operational Security Framework

#### Stealth Configuration | OPSEC Measure | Implementation | Detection Avoidance |
|---------------|----------------|---------------------| | **Query Timing** | Random 30-180 second
intervals | Avoid pattern recognition | | **Session Management** | Rotate every 50-100 queries |
Prevent behavior profiling | | **User Agent Rotation** | Realistic browser signatures | Avoid
automated detection | | **IP Address Rotation** | VPN/Proxy cycling | Geographic distribution | |
**Search Pattern Variation** | Randomized query structures | Prevent algorithmic detection |

#### Risk Assessment Matrix | Risk Level | Queries | Precautions | Legal Considerations |
|------------|---------|-------------|---------------------| | **CRITICAL** | Credentials, admin
access | Maximum OPSEC, legal review | Authorization required | | **HIGH** | Internal documents,
configs | Enhanced stealth measures | Careful documentation | | **MEDIUM** | Employee data,
directories | Standard OPSEC protocols | Monitor for detection | | **LOW** | Public information |
Basic stealth sufficient | Standard practices |

### Intelligence Analysis Framework

#### Result Classification

```
Intelligence Value Assessment:
├── Critical Intelligence
│   ├── Administrative credentials
│   ├── Database access information
│   ├── Internal network details
│   └── Security vulnerabilities
├── High-Value Intelligence
│   ├── Employee directories
│   ├── Financial documents
│   ├── Organizational charts
│   └── Business partnerships
├── Medium-Value Intelligence
│   ├── Contact information
│   ├── Technology stack
│   ├── Social media profiles
│   └── Public documents
└── Supporting Intelligence
    ├── General company information
    ├── Public announcements
    ├── Marketing materials
    └── Basic web presence
```

#### Confidence Scoring - **Verified (90-100%)**: Multiple independent confirmations - **Probable
(70-89%)**: Single reliable source or logical inference - **Possible (50-69%)**: Circumstantial
evidence or single unconfirmed source - **Unconfirmed (0-49%)**: Requires additional verification

### Success Metrics

| Metric | Quick | Standard | Comprehensive | |--------|-------|----------|---------------| |
**Intelligence Nodes** | 50+ | 200+ | 1000+ | | **Source Diversity** | 3+ engines | 5+ engines | All
available | | **Depth Coverage** | Surface | Moderate | Deep | | **Time Investment** | 30-60 min |
1-3 hours | 4-8 hours | | **OPSEC Compliance** | Standard | Enhanced | Maximum |

### Usage Examples

```bash
# Corporate intelligence reconnaissance
/google-hacking "acme-corp.com" corporate-intelligence standard

# Personal intelligence gathering
/google-hacking "john.doe@company.com" personal-intelligence comprehensive

# Czech company investigation
/google-hacking "12345678" czech-osint-specialized standard

# Vulnerability assessment
/google-hacking "target-domain.com" vulnerability-assessment comprehensive

# Quick reconnaissance
/google-hacking "example.com" reconnaissance quick
```

Engaging Google Hacking Specialist for advanced search engine intelligence exploitation with maximum
operational security...

---

**Migration Information**: - **Source**: .claude/commands/google-hacking.md - **Migrated**:
2025-11-13T21:04:47.461777Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
