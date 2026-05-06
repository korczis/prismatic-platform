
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

**MANDATORY FIRST ACTION** (binding for `/person-investigate`):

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


# Person Investigation Command

## Command Specification

```yaml
command-spec:
  name: "person-investigate"
  description: "Execute Czech Registry Person Investigation with ARCHER SUPREME protocols"
  usage: "/person-investigate \"Name Surname\" birth_year [options]"
  category: "intelligence"
  priority: "P1-CRITICAL"
  agent: "czech-registry-person-investigator"

  parameters:
    name:
      type: "string"
      required: true
      description: "Full name of the person (e.g., 'Jan Novák')"
      example: "Jan Novák"

    birth_year:
      type: "integer"
      required: true
      description: "Birth year for identity verification"
      range: [1900, 2020]
      example: 1985

    depth:
      type: "string"
      required: false
      default: "standard"
      options: ["basic", "standard", "comprehensive"]
      description: "Investigation depth level"

    format:
      type: "string"
      required: false
      default: "text"
      options: ["text", "json", "pdf"]
      description: "Report output format"

    output:
      type: "string"
      required: false
      description: "Output file path (default: display in chat)"

    include_legal_history:
      type: "boolean"
      required: false
      default: true
      description: "Include legal history analysis"

    include_business_network:
      type: "boolean"
      required: false
      default: true
      description: "Include business network analysis"

    max_companies:
      type: "integer"
      required: false
      default: 50
      description: "Maximum companies to analyze"
      range: [1, 200]

  integration:
    mix_task: "investigate.person"
    module: "Prismatic.Investigations.PersonInvestigation"
    dependencies:
      - "Czech Registry Clients (ARES, Justice.cz)"
      - "CER Compliance Platform"
      - "Investigation Infrastructure"
      - "Report Builder"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Execute comprehensive due diligence investigations for individuals using Czech Republic public registries. This command orchestrates ARCHER SUPREME investigation protocols to deliver professional-grade reports for compliance, risk assessment, and business intelligence purposes.

## Usage Examples

### Basic Investigation
```
/person-investigate "Jan Novák" 1985
```

### Comprehensive Investigation with Full Analysis
```
/person-investigate "Jan Novák" 1985 depth:comprehensive include_legal_history:true include_business_network:true max_companies:100
```

### Generate PDF Report for Client
```
/person-investigate "Jan Novák" 1985 format:pdf output:client_report.pdf
```

### JSON Output for API Integration
```
/person-investigate "Jan Novák" 1985 format:json output:investigation.json
```

### Quick Risk Assessment
```
/person-investigate "Jan Novák" 1985 depth:basic max_companies:10
```

## Investigation Scope

### Data Sources Accessed
- **ARES** - Administrative Register of Economic Subjects
- **Justice.cz** - Official Czech Ministry of Justice registries
- **ISIR** - Insolvency Register
- **Commercial Register** - Business entity registration
- **Court Cases Registry** - Legal proceedings
- **Enforcement Registry** - Executive proceedings

### Analysis Components
1. **Identity Verification** - Registry cross-reference and confidence scoring
2. **Business Network Discovery** - Associated companies and roles
3. **Legal Intelligence** - Court cases, insolvency, enforcement proceedings
4. **Risk Assessment** - CER-compliant scoring and compliance status
5. **Professional Reporting** - ARCHER SUPREME style classified reports

## Expected Output

### ARCHER SUPREME Report Format
```
═══════════════════════════════════════════════════════════════════════════════
🎯 ARCHER SUPREME COSMIC CLEARANCE
CZECH REGISTRY DUE DILIGENCE REPORT
═══════════════════════════════════════════════════════════════════════════════

📋 SUBJECT IDENTIFICATION
• Full Name: Jan Novák
• Birth Year: 1985
• Investigation ID: PERSON-1985-a1b2c3d4-1638360000000
• Generated: 2025-12-06 14:30:15 UTC
• Confidence Level: 89.2%

🚨 CLASSIFICATION: 🟢 MINIMAL RISK

📊 EXECUTIVE SUMMARY
⚡ RISK CLASSIFICATION: MINIMAL 🟢
🏢 BUSINESS NETWORK: 3 associated entities discovered
⚖️ LEGAL INTELLIGENCE: 0 legal records identified
🛡️ COMPLIANCE STATUS: ✅ COMPLIANT

[... detailed sections follow ...]
```

### Performance Metrics
- **Typical Duration**: 5-15 seconds for standard investigation
- **Comprehensive Analysis**: 15-30 seconds with full scope
- **API Rate Limits**: Automatically handled with retry logic
- **Data Points**: 10-50+ information elements discovered

## Integration Points

### Platform Integration
- **PersonInvestigation Module** - Core investigation orchestration
- **Czech Registry Clients** - ARES, Justice.cz API integrations
- **CER Platform** - Risk assessment and compliance scoring
- **Report Builder** - Professional report synthesis
- **Investigation Storage** - Database persistence and retrieval

### CLI Command
```bash
mix investigate.person "Jan Novák" 1985 --depth comprehensive --format pdf
```

### Programmatic API
```elixir
{:ok, report} = Prismatic.Investigations.PersonInvestigation.investigate("Jan Novák", 1985,
  depth: :comprehensive,
  include_legal_history: true,
  include_business_network: true
)
```

## Success Criteria

### Investigation Quality Gates
- ✅ **Identity Confidence** ≥ 70% (high confidence identification)
- ✅ **Registry Coverage** ≥ 3 data sources accessed
- ✅ **Business Discovery** - All associated entities identified
- ✅ **Legal Completeness** - Full legal history analysis
- ✅ **Risk Assessment** - CER-compliant scoring completed
- ✅ **Report Generation** - ARCHER SUPREME format produced

### Performance Requirements
- **Response Time** ≤ 30 seconds for comprehensive investigation
- **Success Rate** ≥ 95% for valid person queries
- **Data Quality** ≥ 90% accuracy for discovered information
- **Compliance** - 100% adherence to Czech data protection regulations

## Error Handling

### Common Error Scenarios
- **Invalid Name Format** - Clear guidance on proper name formatting
- **Birth Year Out of Range** - Validation with helpful error messages
- **Registry Unavailable** - Graceful degradation with partial results
- **Rate Limit Exceeded** - Automatic retry with exponential backoff
- **Network Timeouts** - Fallback to cached data where available

### Fallback Behavior
- **Partial Data** - Generate report with available information
- **Service Outages** - Use cached data and mark uncertainties
- **Invalid Results** - Clear confidence scoring and data quality indicators

## Security & Compliance

### Data Protection
- **Purpose Limitation** - Only collect data necessary for due diligence
- **Retention Policy** - Automatic data purging after investigation lifecycle
- **Access Control** - Role-based access to investigation results
- **Audit Trail** - Complete logging of all investigation activities

### Regulatory Compliance
- **GDPR Compliance** - Lawful basis for processing personal data
- **Czech Data Protection** - Adherence to national data protection standards
- **Banking Regulations** - KYC/AML compliance support
- **Professional Standards** - Due diligence best practices

## Future Enhancements

### Planned Features (Phase 2)
- **Real-time Monitoring** - Continuous registry change detection
- **International Registries** - EU cross-border entity discovery
- **Enhanced Property Records** - Real estate ownership analysis
- **Social Media Intelligence** - Public social media profiling
- **Criminal Records** - Integration with authorized criminal databases

### Advanced Analytics (Phase 3)
- **Network Graph Analysis** - Visual business relationship mapping
- **Risk Prediction Models** - ML-based future risk assessment
- **Automated Compliance Scoring** - Industry-specific risk models
- **Multi-person Investigations** - Family/associate network analysis

---

**Built for compliance. Designed for excellence. Ready for production.**

*ARCHER SUPREME Czech Registry Investigation Command*
*Last Updated: 2025-12-06*
*Classification: Production Ready*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
