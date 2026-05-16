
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

**MANDATORY FIRST ACTION** (binding for `/email-osint`):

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


# /email-osint - Command Specification

**Command**: `/email-osint` **Agent**: `email-intelligence-specialist` **Category**: intelligence
**Priority**: high

## Description

Comprehensive email-to-profile OSINT investigation with mesh expansion

## Command Specification

`command-spec yaml command-spec: id: "email-osint" name: "/email-osint" version: "1.0.0" agent: "email-intelligence-specialist" invocation: prefix: "/" argument_hint: "[target-email] [investigation-depth]" model: "claude-opus-4.5" tools: [Task, WebFetch, Read, Write, Edit, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "high" source: ".claude/commands/email-osint.md" migrated_at: "2025-11-13T21:04:45.747897Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **email-intelligence-specialist** agent, which provides: - Strategic
execution capabilities - Expert domain knowledge - Coordinated multi-agent workflows -
Quality-assured deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Usage Examples

```bash
/email-osint korczis@gmail.com quick

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

```bash
/email-osint john.doe@company.com comprehensive
```

```bash
/email-osint jan.novak@seznam.cz standard
```

## Original Documentation

# 📧 Email OSINT - Comprehensive Digital Profile Construction

| Attribute | Value | |-----------|-------| | **Classification** | TOP SECRET | | **Operational
Authority** | Email Intelligence Specialist | | **Mission Type** | Comprehensive Digital Profile
Construction | | **Mesh Expansion** | AUTOMATED + SUPERVISED |

Execute comprehensive email-to-profile intelligence construction with continuous mesh expansion.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Target Email** | $1 | | **Investigation Depth** | $2
(default: comprehensive) | | **Mesh Expansion** | CONTINUOUS | | **Learning Mode** | SUPERVISED |

## Email Intelligence Operations

Initiating comprehensive email investigation for: **$1** with depth: **${2:-comprehensive}**

### Investigation Depth Levels

#### Quick Investigation (30-60 minutes) - **Multi-Engine Search**: Google, DuckDuckGo basic search
- **Profile Discovery**: Primary social media and professional profiles - **Basic Classification**:
Platform identification and profile validation - **Mesh Expansion**: Direct email variations only

#### Standard Investigation (2-4 hours) - **Comprehensive Search**: All major search engines +
specialized databases - **Profile Construction**: Detailed profile extraction and cross-reference -
**Location Intelligence**: Address extraction and basic property lookup - **Network Analysis**:
Direct connections and associated accounts - **Temporal Mapping**: Basic timeline construction -
**Mesh Expansion**: Email variations + social handles + phone numbers

#### Comprehensive Investigation (8-24 hours) - **Full Spectrum Search**: All engines + deep web +
specialized OSINT databases - **Advanced Profile Construction**: Multi-source correlation and
validation - **Deep Location Intelligence**: Property ownership, movement patterns, geographic
profiling - **Network Mapping**: Multi-degree connection analysis and influence mapping - **Advanced
Temporal Analysis**: Complete timeline with behavioral patterns - **Photo Intelligence**: EXIF data,
geolocation, device fingerprinting - **Continuous Mesh Expansion**: Automated expansion + supervised
improvements - **Cross-Platform Correlation**: Advanced social media forensics

### Search Engine Orchestration

#### Primary Search Engines

```
Multi-Engine Search Strategy:
├── Google.com (Primary western results)
├── DuckDuckGo.com (Privacy-focused, unfiltered)
├── Bing.com (Microsoft ecosystem integration)
├── Yandex.com (Eastern European and Russian sources)
├── Baidu.com (Chinese sources, if relevant)
└── Specialized Engines (Shodan, Wayback Machine, etc.)
```

#### Czech-Specific Search Enhancement

```
Czech OSINT Integration:
├── Seznam.cz (Czech search engine)
├── Jobs.cz + LMC.eu (Employment records)
├── Sreality.cz (Real estate listings)
├── Business registries (Justice.cz, ARES)
├── Czech social networks (Lidé.cz, etc.)
└── Regional databases (Municipal, cadastral)
```

### Intelligence Classification Framework

#### Profile Classification Matrix | Classification | Description | Extraction Priority | Mesh
Expansion | |----------------|-------------|-------------------|----------------| | **Professional
Profile** | LinkedIn, XING, business directories | HIGH | Company investigation, colleagues | |
**Social Media Profile** | Facebook, Twitter, Instagram, TikTok | HIGH | Social graph, tagged photos
| | **Developer Profile** | GitHub, GitLab, Stack Overflow | MEDIUM | Code repositories, technical
skills | | **Creative Portfolio** | Behance, Dribbble, DeviantArt | MEDIUM | Client work, creative
network | | **Forum Participation** | Reddit, Quora, specialized forums | LOW | Discussion topics,
expertise areas | | **E-commerce Activity** | eBay, Amazon, marketplace reviews | LOW | Purchase
patterns, preferences | | **Real Estate Presence** | Property listings, rental ads | HIGH | Property
ownership, location history | | **Business Registration** | Company filings, business directories |
HIGH | Business ownership, partnerships |

### Location Intelligence Pipeline

#### Address Extraction and Analysis

```elixir
Location Intelligence Workflow:
├── Address Pattern Recognition
│   ├── Czech Format: "Street 123, 123 45 City"
│   ├── US Format: "123 Street, City State ZIP"
│   ├── EU Format: "Street 123, Postal City"
│   └── International Variations
├── Address Validation and Standardization
├── Geocoding and Coordinate Mapping
├── Property Registry Lookup
│   ├── Czech Cadastral Registry
│   ├── Property Ownership Records
│   ├── Building Permits and History
│   └── Market Value Assessment
├── Reverse Address Investigation
│   ├── Other Residents/Occupants
│   ├── Business Registrations at Address
│   ├── Historical Address Usage
│   └── Neighborhood Analysis
└── Geographic Pattern Analysis
    ├── Movement Patterns
    ├── Location Frequency
    ├── Time-based Location Correlation
    └── Geographic Network Mapping
```

### Continuous Mesh Expansion

#### Automated Expansion Triggers - **Email Variations**: username variations, domain alternatives,
historical addresses - **Phone Numbers**: Found phone numbers → reverse phone lookup → additional
profiles - **Names**: Full names, nicknames → name-based searches → identity verification -
**Addresses**: Physical addresses → reverse address lookup → property records → neighbors - **Social
Handles**: Username patterns → cross-platform account discovery - **Organizations**: Associated
companies → employee directories → business networks - **Photo Metadata**: EXIF data → location
history → device fingerprinting

#### Supervised Learning Integration

```
Feedback Collection Workflow:
├── Extraction Quality Assessment
│   ├── Completeness Rating (1-10)
│   ├── Accuracy Verification
│   ├── Missing Data Identification
│   └── Incorrect Data Flagging
├── Improvement Suggestions
│   ├── Missing Fields ("Address not extracted")
│   ├── Pagination Issues ("50 more pages available")
│   ├── Selector Problems ("Wrong CSS selector")
│   └── Anti-Detection Needed ("Site blocking requests")
├── Code Generation Improvements
│   ├── Automatic Selector Enhancement
│   ├── Pagination Logic Addition
│   ├── Field Extraction Expansion
│   └── Anti-Detection Implementation
└── Learning Model Updates
    ├── Pattern Recognition Improvement
    ├── Classification Accuracy Enhancement
    ├── Extraction Template Updates
    └── Success Rate Optimization
```

### Advanced Investigation Workflows

#### Phase 1: Initial Discovery (30-60 minutes)

```
Discovery Operations:
├── Multi-Engine Search Orchestration
├── Result Classification and Prioritization
├── Profile Platform Identification
├── Initial Data Extraction
└── Mesh Expansion Opportunity Mapping
```

#### Phase 2: Deep Profile Construction (2-4 hours)

```
Profile Construction:
├── Cross-Platform Profile Correlation
├── Identity Verification and Consolidation
├── Personal Information Extraction
├── Professional Background Analysis
├── Social Network Mapping
└── Digital Footprint Timeline
```

#### Phase 3: Location Intelligence (1-2 hours)

```
Location Analysis:
├── Address Extraction and Validation
├── Property Ownership Investigation
├── Geographic Pattern Analysis
├── Movement Timeline Construction
├── Neighborhood Network Analysis
└── Real Estate Intelligence
```

#### Phase 4: Network Expansion (3-6 hours)

```
Network Investigation:
├── Social Connection Mapping
├── Professional Network Analysis
├── Family and Personal Relations
├── Business Partnership Investigation
├── Influence Network Construction
└── Association Pattern Recognition
```

#### Phase 5: Temporal Correlation (1-2 hours)

```
Timeline Analysis:
├── Activity Timeline Construction
├── Location Movement Patterns
├── Behavioral Pattern Recognition
├── Event Correlation Analysis
├── Life Event Identification
└── Predictive Pattern Analysis
```

#### Phase 6: Intelligence Synthesis (1-2 hours)

```
Final Analysis:
├── Cross-Source Verification
├── Confidence Scoring
├── Gap Analysis
├── Risk Assessment
├── Intelligence Report Generation
└── Follow-up Investigation Planning
```

### Specialized Czech Integration

#### Czech OSINT Capabilities - **Business Registry Integration**: ARES database, Justice.cz company
records - **Property Registry Access**: Cadastral records, ownership history - **Employment
Intelligence**: Jobs.cz, LMC.eu professional profiles - **Real Estate Analysis**: Sreality.cz,
property listings, market analysis - **Social Network Coverage**: Czech-specific platforms and
communities - **Government Database Access**: Public records, municipal databases

### Anti-Detection and Stealth

#### Advanced Stealth Configuration

```
Stealth Operations Matrix:
├── User Agent Rotation (50+ realistic signatures)
├── Proxy Chain Management (Geographic distribution)
├── Request Timing Randomization (Human-like patterns)
├── Session Management (Cookie persistence, referrer simulation)
├── Browser Fingerprinting (Screen resolution, timezone, language)
├── Traffic Pattern Obfuscation (Request spacing, burst avoidance)
└── Detection Evasion (CAPTCHA bypass, rate limit handling)
```

### Success Metrics and Quality Assurance

#### Investigation Success Criteria | Metric | Quick | Standard | Comprehensive |
|--------|-------|----------|---------------| | **Profile Coverage** | 60%+ | 80%+ | 95%+ | | **Data
Accuracy** | 90%+ | 95%+ | 98%+ | | **Source Diversity** | 5+ sources | 15+ sources | 50+ sources |
| **Mesh Expansion** | 2 degrees | 3 degrees | 5+ degrees | | **Timeline Completeness** | Basic |
Detailed | Comprehensive | | **Location Intelligence** | Basic | Advanced | Complete |

#### Quality Assurance Framework - **Multi-Source Verification**: 3+ independent source confirmation
- **Cross-Platform Validation**: Account linking verification - **Temporal Consistency**: Timeline
logical coherence - **Geographic Validation**: Location pattern verification - **Identity
Confidence**: Statistical identity matching

### Usage Examples

```bash
# Quick personal email investigation
/email-osint korczis@gmail.com quick

# Comprehensive business email analysis
/email-osint john.doe@company.com comprehensive

# Standard investigation with Czech focus
/email-osint jan.novak@seznam.cz standard

# Investigation with specific mesh expansion
/email-osint target@domain.com comprehensive --expand-social --expand-location
```

### Interactive Improvement Workflow

#### Supervised Learning Session

```
Interactive Feedback Collection:
├── "Was pagination missed?" → Automatic pagination code generation
├── "Address not extracted?" → Enhanced address extraction selectors
├── "Phone number incomplete?" → Phone number parsing improvement
├── "Social profiles missing?" → Cross-platform search enhancement
├── "Timeline gaps identified?" → Temporal analysis refinement
└── "Anti-detection needed?" → Stealth configuration upgrade
```

## Integration with Universal Investigation Command

**For automated email investigation routing, use the universal investigation command:**

```bash
# Automatic email investigation via universal command
/investigate korczis@gmail.com comprehensive

# Specialized email investigation (this command)
/email-osint korczis@gmail.com comprehensive
```

The `/investigate` command automatically detects email addresses and routes to this specialized
email intelligence workflow, while providing additional multi-agent coordination and cross-domain
correlation.

**Related Commands**: - `/investigate` - Universal investigation command with intelligent routing -
`/ghost-recon` - Maximum stealth email investigation - `/delta-force` - Precision email intelligence
extraction - `/osint-engines` - Multi-engine email-focused search

---

Engaging Email Intelligence Specialist for comprehensive digital profile construction with
continuous mesh expansion and supervised learning integration...

---

**Migration Information**: - **Source**: .claude/commands/email-osint.md - **Migrated**:
2025-11-13T21:04:45.749404Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
