
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 4
  max_agents: 8
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/investigate`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (4) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 4 and 8 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /investigate - Command Specification

**Command**: `/investigate` **Agent**: `strategic-command` **Category**: general **Priority**:
normal

## Description

Comprehensive multi-domain investigation command - Central investigation hub for any subject type

## Command Specification

`command-spec yaml command-spec: id: "investigate" name: "/investigate" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[SUBJECT] [investigation-depth]" model: "claude-opus-4.5" tools: [Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "general" priority: "normal" source: ".claude/commands/investigate.md" migrated_at: "2025-11-13T21:04:44.898401Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Usage Examples

```bash
/investigate korczis@gmail.com comprehensive

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

```bash
/investigate IČO:12345678 standard
```

```bash
/investigate example.com quick
```

## Original Documentation

# 🔍 /investigate - Universal Investigation Command

| Attribute | Value | |-----------|-------| | **Classification** | TOP SECRET | | **Operational
Authority** | Investigation Intelligence Commander | | **Mission Type** | Comprehensive Multi-Domain
Investigation | | **Auto-Routing** | INTELLIGENT SUBJECT DETECTION |

Central command for investigating any subject with intelligent routing to specialized agents.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Subject** | $1 (email, domain, company, person,
phone, IP, etc.) | | **Investigation Depth** | $2 (default: comprehensive) | | **Auto-Routing** |
ENABLED | | **Multi-Agent Coordination** | AUTOMATIC |

## Universal Investigation Command

Initiating comprehensive investigation for: **$1** with depth: **${2:-comprehensive}**

### Subject Auto-Detection and Routing

The `/investigate` command intelligently detects subject type and routes to appropriate specialized
agents:

```
Subject Type Detection:
├── Email Address (user@domain.com) → Email Intelligence Specialist
├── Domain (example.com, https://example.com) → Domain/Infrastructure Analysis
├── Czech Company (IČO: 12345678) → Czech Business Intelligence Specialist
├── Person Name (Jan Novák) → Multi-Source Person Investigation
├── Phone Number (+420 XXX XXX XXX) → Phone Intelligence Analysis
├── IP Address (192.168.1.1) → Infrastructure Intelligence
├── Social Handle (@username) → Social Media Intelligence
├── Crypto Address (0x..., bc1...) → Cryptocurrency Intelligence
├── Address (Physical location) → Property Intelligence
└── Unknown/Complex → Investigation Intelligence Commander (orchestration)
```

### Investigation Depth Levels

#### Quick Investigation (30-60 minutes) - **Automated Discovery**: Multi-engine search across
primary sources - **Basic Profile**: Core identity and presence validation - **Primary Sources**:
Main registries, social media, search engines - **Quick Risk Assessment**: Immediate red flags and
alerts - **Deliverable**: Executive summary with key findings

#### Standard Investigation (2-4 hours) - **Comprehensive Discovery**: All major sources and
specialized databases - **Detailed Profile**: Cross-referenced identity validation - **Network
Analysis**: Direct connections and associations - **Risk Assessment**: Multi-factor risk scoring -
**Timeline Construction**: Basic temporal analysis - **Deliverable**: Detailed report with evidence

#### Comprehensive Investigation (8-24 hours) - **Full Spectrum Analysis**: All sources including
deep web - **Advanced Profiling**: Multi-source correlation and validation - **Deep Network
Mapping**: Multi-degree relationship analysis - **Advanced Risk Intelligence**: Predictive risk
modeling - **Complete Timeline**: Behavioral pattern analysis - **Location Intelligence**:
Geographic profiling and movement patterns - **Financial Analysis**: Asset discovery and financial
profiling - **Deliverable**: Complete intelligence package with recommendations

#### Strategic Investigation (24+ hours) - **Extended Operations**: Long-term systematic collection
- **Intelligence Fusion**: Multi-domain correlation and synthesis - **Strategic Assessment**: Threat
modeling and scenario analysis - **Continuous Monitoring**: Real-time alert system setup -
**Deliverable**: Strategic intelligence briefing with ongoing monitoring

### Subject-Specific Investigation Capabilities

#### Email Address Investigation

```
Email Intelligence Operations:
├── Identity Discovery: Name, age, location, employment
├── Profile Construction: Social media, professional networks
├── Network Mapping: Contacts, associations, relationships
├── Digital Footprint: Online presence, activity patterns
├── Photo Intelligence: EXIF data, geolocation, timeline
├── Data Breach Analysis: Compromised credentials, leaked data
└── Deliverable: Complete digital profile with evidence
```

#### Domain/Website Investigation

```
Infrastructure Intelligence:
├── Domain Registration: WHOIS, registrar, history
├── DNS Analysis: A, AAAA, MX, TXT records, nameservers
├── Infrastructure Mapping: Hosting, CDN, technology stack
├── Security Assessment: SSL/TLS, vulnerabilities, exposures
├── Content Analysis: Site structure, keywords, metadata
├── Network Analysis: Subdomains, related domains, IP ranges
├── Historical Analysis: Archive.org, domain history
└── Deliverable: Complete infrastructure report
```

#### Czech Company Investigation

```
Czech Business Intelligence:
├── ARES Registry: Company details, statutory bodies, financials
├── Justice.cz Commercial Register: Complete company filings
├── ISIR Insolvency: Insolvency proceedings, bankruptcy risks
├── Ownership Structure: Shareholders, beneficial owners
├── Financial Analysis: Financial statements, ratios, trends
├── Legal Intelligence: Court cases, proceedings, judgments
├── Property Holdings: Real estate, cadastral records
├── Media Intelligence: News coverage, reputation analysis
└── Deliverable: Complete due diligence report
```

#### Person Investigation

```
Personal Intelligence Operations:
├── Identity Verification: Name variants, DOB, location
├── Professional Background: Employment, education, skills
├── Social Network Analysis: Connections, influence, activity
├── Digital Presence: Social media, forums, websites
├── Property Intelligence: Real estate ownership, addresses
├── Business Interests: Company ownership, directorships
├── Legal Intelligence: Court records, legal proceedings
├── Media Analysis: News mentions, public statements
└── Deliverable: Complete personal profile
```

#### Phone Number Investigation

```
Phone Intelligence Analysis:
├── Carrier Identification: Network operator, type (mobile/landline)
├── Geographic Location: Country, region, city
├── Reverse Lookup: Owner name, address, details
├── Social Media Links: Accounts associated with number
├── Data Breach Analysis: Leaked phone records
├── Spam/Fraud Assessment: Reputation scoring
└── Deliverable: Phone intelligence report
```

#### IP Address Investigation

```
Infrastructure Intelligence:
├── Geolocation: Country, region, city, coordinates
├── ISP/Organization: Network owner, ASN details
├── Reverse DNS: Hostname resolution
├── Port Scanning: Open services, vulnerabilities (Shodan)
├── Network Range: CIDR block, related IPs
├── Threat Intelligence: Malicious activity, reputation
├── Historical Analysis: Previous activities, changes
└── Deliverable: Infrastructure intelligence report
```

### Multi-Agent Orchestration

#### Specialized Agent Deployment Matrix

```yaml
Email Investigation:
  Primary: email-intelligence-specialist
  Supporting: social-media-network-analyst, osint-intelligence-operative
  Duration: 2-8 hours
  Deliverable: Digital profile package

Domain Investigation:
  Primary: multi-engine-osint-specialist
  Supporting: osint-shodan-specialist, osint-censys-specialist
  Duration: 1-4 hours
  Deliverable: Infrastructure analysis report

Czech Company Investigation:
  Primary: czech-business-intelligence-specialist
  Supporting: czech-financial-forensics-expert, czech-legal-intelligence-operative
  Duration: 4-12 hours
  Deliverable: Due diligence package

Person Investigation:
  Primary: investigation-intelligence-commander
  Supporting: osint-intelligence-operative, cross-border-identity-specialist
  Duration: 4-24 hours
  Deliverable: Complete personal intelligence dossier

Phone Investigation:
  Primary: osint-intelligence-operative
  Supporting: cross-border-identity-specialist
  Duration: 1-3 hours
  Deliverable: Phone intelligence brief

IP/Infrastructure Investigation:
  Primary: osint-shodan-specialist
  Supporting: osint-censys-specialist, cyber-threat-risk-analyst
  Duration: 2-6 hours
  Deliverable: Infrastructure security assessment
```

### Investigation Workflow

#### Phase 1: Subject Analysis and Routing (5-10 minutes)

```
Subject Classification:
├── Parse and identify subject type
├── Validate subject format and existence
├── Select appropriate investigation agents
├── Determine investigation scope and depth
├── Allocate resources and timeline
└── Initialize investigation tracking
```

#### Phase 2: Primary Intelligence Collection (30 minutes - 4 hours)

```
Multi-Source Collection:
├── Search engine orchestration (Google, DuckDuckGo, Bing, Yandex)
├── Registry and database queries (ARES, WHOIS, etc.)
├── Social media intelligence gathering
├── Public records analysis
├── Specialized database searches
└── Initial correlation and validation
```

#### Phase 3: Deep Investigation and Analysis (1-8 hours)

```
Comprehensive Analysis:
├── Cross-reference validation (3+ source confirmation)
├── Network relationship mapping
├── Timeline construction and correlation
├── Location intelligence and geographic profiling
├── Financial analysis and asset discovery
├── Risk assessment and threat modeling
└── Evidence collection and preservation
```

#### Phase 4: Intelligence Fusion and Synthesis (1-2 hours)

```
Intelligence Integration:
├── Multi-source data correlation
├── Confidence scoring and validation
├── Gap analysis and missing data identification
├── Pattern recognition and behavioral analysis
├── Risk scoring and threat assessment
├── Actionable intelligence extraction
└── Strategic recommendations development
```

#### Phase 5: Reporting and Deliverables (30 minutes - 2 hours)

```
Report Generation:
├── Executive summary creation
├── Detailed findings documentation
├── Evidence compilation and indexing
├── Visual intelligence (charts, graphs, network diagrams)
├── Risk assessment and recommendations
├── Follow-up investigation suggestions
└── Continuous monitoring setup (if requested)
```

### Investigation Report Structure

```markdown
# Investigation Report: [SUBJECT]

## Executive Summary
- Subject identification and validation
- Key findings (top 5-10 critical discoveries)
- Risk assessment summary
- Immediate recommendations

## Subject Profile
- Identity information (validated)
- Contact information
- Location intelligence
- Professional background
- Digital presence overview

## Network Analysis
- Direct connections and associations
- Relationship mapping
- Influence and network position
- Key contacts and intermediaries

## Financial Intelligence
- Asset discovery
- Business interests
- Property holdings
- Financial risk indicators

## Risk Assessment
- Multi-factor risk scoring
- Threat indicators and red flags
- Vulnerability analysis
- Mitigation recommendations

## Timeline and Activity Analysis
- Activity timeline
- Behavioral patterns
- Location movement patterns
- Significant events

## Evidence Index
- Source documentation
- Screenshot archive
- Document repository
- Data verification records

## Recommendations
- Immediate actions
- Follow-up investigations
- Continuous monitoring setup
- Risk mitigation strategies

## Appendices
- Technical details
- Raw data exports
- Methodology notes
- Source reliability assessment
```

### Czech-Specific Investigation Enhancement

```
Czech Intelligence Integration:
├── Business Registries: ARES, Justice.cz, Commercial Register
├── Property Records: ČÚZK Cadastral Registry
├── Insolvency Database: ISIR insolvency proceedings
├── Court Records: InfoSoud, Justice.cz case databases
├── Media Monitoring: Czech news sources, Seznam.cz
├── Employment Intelligence: Jobs.cz, LMC.eu platforms
├── Social Networks: Czech-specific platforms
└── Government Databases: Municipal, regional sources
```

### Advanced Investigation Features

#### Multi-Degree Network Expansion - **1st Degree**: Direct connections (friends, family,
colleagues) - **2nd Degree**: Connections of connections - **3rd Degree**: Extended network analysis
- **Pattern Detection**: Relationship pattern recognition - **Influence Mapping**: Network position
and influence analysis

#### Temporal Intelligence Analysis - **Timeline Construction**: Complete activity timeline -
**Pattern Recognition**: Behavioral and temporal patterns - **Predictive Analysis**: Future behavior
prediction - **Anomaly Detection**: Unusual activity identification - **Event Correlation**:
Cross-event relationship analysis

#### Geographic Intelligence - **Location Profiling**: Primary locations and movement patterns -
**Geofencing Analysis**: Geographic boundaries and patterns - **Property Intelligence**: Real estate
ownership and history - **Proximity Analysis**: Location-based relationship mapping - **Route
Analysis**: Travel patterns and preferences

### Security and Compliance

#### Operational Security - **Attribution Control**: Zero-trace investigation methodology - **Data
Protection**: Encrypted storage and transmission - **Access Control**: Role-based investigation
access - **Audit Trail**: Complete investigation logging - **Evidence Chain**: Custody and
provenance tracking

#### Legal and Ethical Compliance - **GDPR Compliance**: Personal data protection - **Legitimate
Purpose**: Legal investigation justification - **Proportionality**: Scope limited to investigation
needs - **Transparency**: Clear methodology documentation - **Accountability**: Investigation
oversight and review

### Usage Examples

```bash
# Email investigation
/investigate korczis@gmail.com comprehensive

# Czech company investigation
/investigate IČO:12345678 standard

# Domain investigation
/investigate example.com quick

# Person investigation
/investigate "Jan Novák" comprehensive

# Phone investigation
/investigate "+420 777 123 456" standard

# IP investigation
/investigate 192.168.1.1 quick

# Social media investigation
/investigate @username standard

# Multiple subjects investigation
/investigate "korczis@gmail.com, example.com, IČO:12345678" comprehensive
```

### Investigation Quality Metrics

| Metric | Quick | Standard | Comprehensive | Strategic |
|--------|-------|----------|---------------|-----------| | **Source Coverage** | 5-10 | 15-30 |
50-100+ | 100-500+ | | **Data Accuracy** | 90%+ | 95%+ | 98%+ | 99%+ | | **Network Depth** | 1
degree | 2 degrees | 3-5 degrees | 5+ degrees | | **Timeline Detail** | Basic | Detailed | Complete
| Comprehensive | | **Risk Assessment** | Basic | Standard | Advanced | Strategic | | **Report
Pages** | 5-10 | 20-40 | 50-100+ | 100-500+ |

### Emergency Investigation Protocol

```
Crisis Investigation Workflow:
├── Immediate Threat Assessment (15 minutes)
├── Priority Intelligence Collection (1 hour)
├── Rapid Analysis and Correlation (30 minutes)
├── Emergency Briefing Preparation (15 minutes)
├── Stakeholder Notification (immediate)
├── Continuous Monitoring Activation
└── Follow-up Investigation Planning
```

### Integration with Other Commands

- **/ghost-recon**: Maximum stealth investigation mode - **/delta-force**: Precision targeted
investigation - **/green-beret**: Unconventional investigation tactics - **/email-osint**:
Specialized email investigation - **/osint-engines**: Multi-engine search operations -
**/czech-tactical**: Czech-specific rapid response

---

## Command Execution

Engaging Investigation Intelligence Commander for comprehensive multi-domain investigation with
intelligent subject detection, automated agent routing, and strategic intelligence fusion...

**Investigation initiated for**: $1 **Investigation depth**: ${2:-comprehensive} **Multi-agent
coordination**: ACTIVE **Intelligence fusion**: ENABLED **Reporting**: COMPREHENSIVE

---

**Migration Information**: - **Source**: .claude/commands/investigate.md - **Migrated**:
2025-11-13T21:04:44.900140Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
