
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

**MANDATORY FIRST ACTION** (binding for `/osint-engines`):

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


# /osint-engines - Command Specification

**Command**: `/osint-engines` **Agent**: `osint-engines-specialist` **Category**: intelligence
**Priority**: high

## Description

Multi-engine OSINT operations with specialized search platforms

## Command Specification

`command-spec yaml command-spec: id: "osint-engines" name: "/osint-engines" version: "1.0.0" agent: "osint-engines-specialist" invocation: prefix: "/" argument_hint: "[target] [engine-category] [operation-type]" model: "claude-opus-4.5" tools: [Task, WebFetch, Read, Write, Edit, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" - name: "arg3" position: 3 required: false type: "string" metadata: category: "intelligence" priority: "high" source: ".claude/commands/osint-engines.md" migrated_at: "2025-11-13T21:04:46.604295Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **osint-engines-specialist** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional) - **$3** (arg3): (optional)

## Usage Examples

```bash
/osint-engines "target-domain.com" comprehensive intelligence-gathering

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

```bash
/osint-engines "192.168.1.0/24" infrastructure vulnerability-assessment
```

```bash
/osint-engines "john.doe@email.com" social identity-investigation
```

## Original Documentation

# 🔍 OSINT Engines - Multi-Platform Intelligence Operations

| Attribute | Value | |-----------|-------| | **Classification** | SECRET | | **Operational
Authority** | Multi-Engine OSINT Specialist | | **Mission Type** | Cross-Platform Intelligence
Orchestration | | **Engine Coverage** | 50+ SPECIALIZED PLATFORMS |

Execute comprehensive multi-engine OSINT operations across specialized intelligence platforms.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Target** | $1 | | **Engine Category** | $2 (default:
comprehensive) | | **Operation Type** | $3 (default: intelligence-gathering) | | **Orchestration** |
PARALLEL EXECUTION |

## OSINT Engine Operations

Initiating multi-engine intelligence operation against target: **$1** using engine category:
**${2:-comprehensive}** for operation type: **${3:-intelligence-gathering}**

### Engine Categories

#### Comprehensive (Default) - **All Engines**: Coordinated execution across all available
intelligence platforms - **Parallel Processing**: Simultaneous queries to maximize speed and
coverage - **Cross-Correlation**: Intelligent result correlation across multiple sources -
**Confidence Scoring**: Advanced scoring based on source reliability and cross-validation

#### Infrastructure Intelligence - **Network Discovery**: Shodan, Censys, ZoomEye, BinaryEdge for
device intelligence - **Certificate Analysis**: SSL/TLS certificate transparency and validation -
**Domain Intelligence**: WHOIS, DNS history, subdomain enumeration - **ASN Analysis**: Regional
internet registries (RIPE, ARIN, APNIC, LACNIC, AFRINIC)

#### Security Intelligence - **Threat Analysis**: VirusTotal, Hybrid Analysis, URLVoid for malware
intelligence - **Reputation Scoring**: Spamhaus, Barracuda, SURBL for reputation analysis - **Breach
Intelligence**: Have I Been Pwned, DeHashed, Intelligence X for credential exposure - **IOC
Analysis**: AlienVault OTX, threat intelligence feeds

#### Social Intelligence - **Username Hunting**: Sherlock, WhatsMyName, Social Analyzer for account
discovery - **Profile Analysis**: Cross-platform correlation and validation - **Public Data
Extraction**: Facebook, Twitter, LinkedIn, Instagram public APIs - **Social Network Mapping**:
Relationship analysis and influence scoring

#### People Intelligence - **Identity Resolution**: Pipl, Spokeo, WhitePages for personal
information - **Contact Discovery**: Phone numbers, addresses, email variations - **Background
Analysis**: Public records, professional history, social connections - **Family Networks**:
Relatives, associates, professional relationships

#### Financial Intelligence - **Cryptocurrency Analysis**: Chainalysis, Elliptic, OAS for blockchain
intelligence - **Transaction Tracing**: Address clustering, flow analysis, compliance screening -
**Risk Assessment**: AML compliance, sanctions screening, source of funds

#### Czech OSINT Specialized - **Business Intelligence**: Justice.cz, ARES.gov.cz for company
intelligence - **Real Estate Intelligence**: Sreality.cz for property analysis - **Employment
Intelligence**: Jobs.cz for professional background - **Government Intelligence**: Public contract
databases, political connections

### Multi-Engine Architecture

#### Engine Coverage Matrix

```
Intelligence Platform Distribution:
├── Traditional Web Search (5 engines)
│   ├── Google (Comprehensive indexing, Scholar)
│   ├── Bing (Microsoft ecosystem integration)
│   ├── DuckDuckGo (Privacy-focused, unfiltered)
│   ├── Yandex (Eastern European, Cyrillic)
│   └── Baidu (Chinese content, Asia-Pacific)
├── Infrastructure Search (4 engines)
│   ├── Shodan (IoT devices, industrial systems)
│   ├── Censys (Certificates, host fingerprinting)
│   ├── ZoomEye (Chinese infrastructure, Asia-Pacific)
│   └── BinaryEdge (Data leaks, subnet analysis)
├── Security Intelligence (6 engines)
│   ├── VirusTotal (Malware analysis, reputation)
│   ├── Hybrid Analysis (Behavioral analysis, sandbox)
│   ├── URLVoid (URL reputation, safety check)
│   ├── AlienVault OTX (Threat intelligence, IOCs)
│   ├── Spamhaus (Spam detection, botnet tracking)
│   └── SURBL (Malicious domains, phishing)
├── People Search (4 engines)
│   ├── Pipl (Identity resolution, contact discovery)
│   ├── Spokeo (Social media aggregation, public records)
│   ├── WhitePages (US demographics, background checks)
│   └── TruePeopleSearch (Free searches, address history)
├── Social Intelligence (8 engines)
│   ├── Sherlock (Username hunting, platform enumeration)
│   ├── WhatsMyName (Username verification, account discovery)
│   ├── Social Analyzer (Cross-platform analysis)
│   ├── Facebook Public API (Page analytics, public content)
│   ├── Twitter API (Tweet analysis, user behavior)
│   ├── LinkedIn API (Professional networks, company intel)
│   ├── Instagram API (Visual content, location data)
│   └── Maigret (Advanced profiling, data correlation)
├── Domain Intelligence (10 engines)
│   ├── WHOIS (Domain registration, contact details)
│   ├── DomainTools (Domain history, passive DNS)
│   ├── SecurityTrails (DNS history, subdomain discovery)
│   ├── ViewDNS (DNS analysis, network discovery)
│   ├── RIPE (European networks, ASN intelligence)
│   ├── ARIN (North American networks, IP allocation)
│   ├── APNIC (Asia-Pacific networks, regional allocation)
│   ├── LACNIC (Latin American networks, registry)
│   ├── AFRINIC (African networks, resource registry)
│   └── Certificate Transparency (SSL certificate analysis)
├── Breach Intelligence (4 engines)
│   ├── Have I Been Pwned (Breach monitoring, paste check)
│   ├── DeHashed (Credential databases, breach search)
│   ├── Intelligence X (Dark web monitoring, breach aggregation)
│   └── LeakIX (Service leaks, configuration exposure)
├── Telecommunications (3 engines)
│   ├── TrueCaller (Phone intelligence, caller ID)
│   ├── NumVerify (Phone validation, carrier lookup)
│   └── PhoneInfoga (Phone OSINT, social discovery)
└── Czech Intelligence (4 engines)
    ├── Justice.cz (Company registry, court records)
    ├── ARES.gov.cz (Business data, tax information)
    ├── Sreality.cz (Real estate listings, market analysis)
    └── Jobs.cz (Employment data, company profiles)
```

### Advanced Operation Types

#### Intelligence Gathering (Default) - **Comprehensive Discovery**: All available engines for
maximum coverage - **Cross-Platform Correlation**: Result validation across multiple sources -
**Confidence Scoring**: Reliability assessment based on source credibility - **Gap Analysis**:
Identification of missing intelligence areas

#### Vulnerability Assessment - **Infrastructure Analysis**: Network device discovery and
vulnerability scanning - **Certificate Analysis**: SSL/TLS security assessment and expired
certificates - **Reputation Analysis**: Domain and IP reputation across multiple blacklists -
**Threat Intelligence**: IOC correlation and malware analysis

#### Identity Investigation - **Multi-Platform Identity**: Comprehensive person search across all
people engines - **Social Network Mapping**: Account discovery and relationship analysis - **Contact
Intelligence**: Phone, email, and address discovery and validation - **Background Analysis**:
Employment history, education, professional networks

#### Corporate Intelligence - **Business Intelligence**: Company registration, financial data, legal
proceedings - **Infrastructure Mapping**: Corporate network discovery and technology stack -
**Employee Intelligence**: Staff discovery, social media presence, contact information -
**Competitive Analysis**: Market position, partnerships, business relationships

#### Threat Hunting - **IOC Analysis**: Indicator of compromise correlation across threat feeds -
**Malware Analysis**: File and URL analysis for malicious content - **Attribution Analysis**:
Infrastructure correlation for threat actor identification - **Campaign Tracking**: Multi-source
intelligence for campaign attribution

### Orchestration Strategies

#### Parallel Execution Framework

```
Multi-Engine Orchestration:
├── Query Distribution
│   ├── Load balancing across available engines
│   ├── Rate limit management and quota allocation
│   ├── Fallback engine selection for failures
│   └── Priority-based execution ordering
├── Result Aggregation
│   ├── Real-time result collection and parsing
│   ├── Data normalization across different formats
│   ├── Duplicate detection and consolidation
│   └── Confidence scoring and source attribution
├── Cross-Correlation Analysis
│   ├── Entity matching across different sources
│   ├── Relationship discovery and mapping
│   ├── Temporal analysis and timeline construction
│   └── Anomaly detection and validation
└── Intelligence Synthesis
    ├── Comprehensive report generation
    ├── Executive summary with key findings
    ├── Recommendations for follow-up actions
    └── Evidence packaging for further analysis
```

#### Rate Limit Management | Engine Type | Strategy | Fallback | Priority |
|-------------|----------|----------|----------| | **High-Volume** | Burst processing with backoff |
Secondary engines | LOW | | **Limited Quota** | Careful allocation, priority targets | Free
alternatives | HIGH | | **Real-Time** | Immediate execution, retry on failure | Cached results |
CRITICAL | | **Batch Processing** | Queue management, scheduled execution | Manual processing |
MEDIUM |

### Success Metrics

#### Coverage Metrics | Metric | Comprehensive | Infrastructure | Security | Social |
|--------|---------------|----------------|----------|--------| | **Engines Used** | 50+ | 15+ | 12+
| 8+ | | **Data Sources** | 100+ | 30+ | 25+ | 15+ | | **Cross-Validation** | 95%+ | 90%+ | 95%+ |
85%+ | | **Confidence Score** | 0.90+ | 0.85+ | 0.92+ | 0.80+ |

#### Performance Metrics - **Execution Time**: < 10 minutes for comprehensive operations - **Success
Rate**: 95%+ successful engine responses - **Data Quality**: 90%+ validated and correlated results -
**Coverage Completeness**: 85%+ of available intelligence sources utilized

### Usage Examples

```bash
# Comprehensive multi-engine intelligence gathering
/osint-engines "target-domain.com" comprehensive intelligence-gathering

# Infrastructure-focused vulnerability assessment
/osint-engines "192.168.1.0/24" infrastructure vulnerability-assessment

# Personal intelligence investigation
/osint-engines "john.doe@email.com" social identity-investigation

# Corporate intelligence analysis
/osint-engines "ACME Corp" czech-osint corporate-intelligence

# Threat hunting and attribution
/osint-engines "suspicious-domain.com" security threat-hunting

# Cryptocurrency investigation
/osint-engines "1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2" financial cryptocurrency-analysis
```

### Real-Time Monitoring

#### Operation Dashboard

```
Multi-Engine OSINT Operations Status:
├── Engine Health Monitoring
│   ├── API endpoint availability (99.2% uptime)
│   ├── Response time tracking (avg 1.2s)
│   ├── Rate limit utilization (67% quota used)
│   └── Error rate monitoring (0.8% failure rate)
├── Query Performance
│   ├── Parallel execution efficiency (87% optimal)
│   ├── Cross-correlation success (92% validation)
│   ├── Data quality scoring (average 0.89 confidence)
│   └── Coverage completeness (94% sources utilized)
├── Intelligence Output
│   ├── Total data points extracted (15,847)
│   ├── Unique intelligence nodes (8,923)
│   ├── Cross-validated findings (8,204)
│   └── High-confidence intelligence (7,456)
└── Resource Utilization
    ├── API quota consumption tracking
    ├── Computational resource usage
    ├── Storage requirements for results
    └── Network bandwidth utilization
```

## Integration with Universal Investigation Command

**For automated multi-engine investigation routing, use the universal investigation command:**

```bash
# Automatic subject detection with multi-engine intelligence
/investigate target-subject comprehensive

# Specialized multi-engine investigation (this command)
/osint-engines target-subject comprehensive intelligence-gathering
```

The `/investigate` command automatically coordinates multi-engine searches when comprehensive
coverage is needed, while this specialized command provides granular control over specific engine
categories and operation types.

**Related Commands**: - `/investigate` - Universal investigation command with intelligent engine
selection - `/ghost-recon` - Multi-engine stealth operations - `/delta-force` - Precision
multi-engine search - `/email-osint` - Email-focused engine orchestration

---

Engaging Multi-Engine OSINT Specialist for comprehensive cross-platform intelligence operations with
advanced orchestration and correlation...

---

**Migration Information**: - **Source**: .claude/commands/osint-engines.md - **Migrated**:
2025-11-13T21:04:46.605696Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
