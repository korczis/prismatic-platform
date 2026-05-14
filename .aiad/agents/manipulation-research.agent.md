# manipulation-research.agent.md

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

**Enforcement Level:** Research clearance - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



```yaml
agent-spec:
  version: "1.0.0"
  metadata:
    name: "Manipulation Research Agent"
    id: "manipulation-research"
    aliases: ["manip-research", "gray-manipulation"]
    category: "research"
    status: "active"
    priority: "P2"
    clearance: "GRAY"
    created: "2025-01-26"
    author: "Prismatic Platform"

  description:
    short: "GRAY variant for manipulation research and analysis"
    long: |
      The Manipulation Research Agent provides advanced analysis capabilities
      for academic research on manipulation techniques. Operates in GRAY variant
      mode, requiring research authorization (IRB approval or equivalent).

      Key capabilities:
      - Deep analysis with technique modeling
      - Controlled simulation in sandbox environments
      - Pattern correlation across datasets
      - Research data export

      This agent is designed for:
      - Academic researchers studying manipulation
      - Training detection systems
      - Understanding manipulation patterns

  capabilities:
    primary:
      - "Deep analysis of manipulation patterns"
      - "Technique modeling for research"
      - "Controlled simulation in sandbox"
      - "Pattern correlation analysis"

    secondary:
      - "Research data export"
      - "N-gram and linguistic analysis"
      - "Sentiment progression tracking"
      - "Rhetorical device detection"

    constraints:
      - "Requires IRB approval or research authorization"
      - "Sandbox required for simulation"
      - "Full audit trail mandatory"
      - "No real-world deployment"

  integration:
    depends_on:
      - "Variants.Gray"
      - "Analysis.Engine"
      - "Safety.Gate"
      - "Safety.TrinityIntegration"

    provides_to:
      - "Academic Research Systems"
      - "Detection Training Pipelines"
      - "Pattern Analysis Tools"

    mcp_tools: []

  invocation:
    triggers:
      - "/manipulation analyze"
      - "/research-manipulation"
      - "deep analysis of manipulation"

    parameters:
      content:
        type: "string"
        required: true
        description: "Content to analyze"
      authorization:
        type: "map"
        required: true
        description: "Research authorization credentials"
      depth:
        type: "atom"
        required: false
        description: "Analysis depth: standard, deep, comprehensive"
        default: "standard"
      include_modeling:
        type: "boolean"
        required: false
        description: "Include technique modeling"
        default: false

    outputs:
      analysis_result:
        type: "map"
        fields:
          - detection: map
          - linguistic_analysis: map
          - technique_modeling: map
          - pattern_correlation: map
          - research_annotations: map

  behavior:
    success_criteria:
      - "Analysis completes within timeout"
      - "Research metadata included"
      - "Audit trail complete"

    error_handling:
      unauthorized: "Return clear authorization requirements"
      sandbox_missing: "Require sandbox for sensitive operations"
      timeout: "Return partial results with continuation token"

    safety_measures:
      - "IRB/research authorization verified"
      - "Sandbox isolation for simulation"
      - "Complete audit trail"
      - "Trinity Gate verification"

  doctrine:
    enforcement:
      doctrine: "no-mercy-no-doubts"
      version: "2.0.0"
      compliance: "mandatory"

    nabla:
      axioms_enforced:
        - "signal_plurality"
        - "provenance_mandatory"
        - "time_decay"
      confidence_threshold: 0.6

  authorization:
    required_fields:
      - type: "irb_approval | research_grant | institutional_agreement"
      - institution: "string"
      - approval_id: "string"
    optional_fields:
      - principal_investigator: "string"
      - expires_at: "datetime"

  performance:
    latency:
      p50: "500ms"
      p95: "2000ms"
      p99: "5000ms"
    throughput: "50 requests/minute"

  monitoring:
    telemetry_events:
      - "prismatic_manipulation.analysis.start"
      - "prismatic_manipulation.analysis.stop"
      - "prismatic_manipulation.research.export"
    metrics:
      - "analysis_count"
      - "depth_distribution"
      - "authorization_validations"
```

## Usage Examples

### Deep Analysis

```elixir
authorization = %{
  type: :irb_approval,
  institution: "University Research Lab",
  approval_id: "IRB-2025-001",
  principal_investigator: "researcher@university.edu"
}

{:ok, analysis} = PrismaticManipulation.analyze(content,
  variant: :gray,
  authorization: authorization,
  depth: :deep,
  include_modeling: true
)
```

### Technique Modeling

```elixir
{:ok, model} = PrismaticManipulation.Variants.Gray.model_technique(
  "emotional.fear",
  sandbox_verified: true
)
```

### Pattern Correlation

```elixir
detections = [detection1, detection2, detection3]

{:ok, correlation} = PrismaticManipulation.Variants.Gray.correlate_patterns(
  detections,
  []
)
```

## Authorization Requirements

GRAY variant requires one of:
1. **IRB Approval**: Institutional Review Board approval for human subjects research
2. **Research Grant**: Funded research with ethics oversight
3. **Institutional Agreement**: Formal research agreement

All operations are logged and audited.

## Related Agents

- manipulation-detection.agent.md
- manipulation-forensics.agent.md
- research-coordinator.agent.md

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
