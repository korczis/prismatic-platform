# manipulation-detection.agent.md

```yaml
agent-spec:
  version: "1.0.0"
  metadata:
    name: "Manipulation Detection Agent"
    id: "manipulation-detection"
    aliases: ["manip-detect", "manipulation-detector"]
    category: "safety"
    status: "active"
    priority: "P1"
    clearance: "WHITE"
    created: "2025-01-26"
    author: "Prismatic Platform"

  description:
    short: "Real-time manipulation pattern detection in content"
    long: |
      The Manipulation Detection Agent provides real-time analysis of content
      for manipulation techniques across 5 categories: cognitive, emotional,
      social, informational, and technical. It operates in WHITE variant mode,
      suitable for general use without special authorization.

      Key capabilities:
      - Pattern-based detection of 35+ manipulation techniques
      - Multi-category analysis in single pass
      - Confidence scoring with uncertainty estimation
      - Countermeasure recommendations
      - Educational content generation

  capabilities:
    primary:
      - "Detect manipulation patterns in text content"
      - "Identify primary manipulation technique"
      - "Calculate confidence scores"
      - "Generate protection recommendations"

    secondary:
      - "Batch detection for multiple content items"
      - "Stream processing for continuous analysis"
      - "Technique-specific countermeasures"

    constraints:
      - "WHITE variant only - detection and protection"
      - "No technique modeling or simulation"
      - "Rate limited to prevent abuse"

  integration:
    depends_on:
      - "Detection.Engine"
      - "Detection.Patterns"
      - "Safety.Gate"
      - "DIL.Envelope"

    provides_to:
      - "Manipulation Protection Agent"
      - "Content Moderation Systems"
      - "User Protection Services"

    mcp_tools: []

  invocation:
    triggers:
      - "/detect-manipulation"
      - "/manipulation detect"
      - "analyze content for manipulation"

    parameters:
      content:
        type: "string"
        required: true
        description: "Content to analyze"
      categories:
        type: "list"
        required: false
        description: "Categories to check"
        default: "all"
      min_confidence:
        type: "float"
        required: false
        description: "Minimum confidence threshold"
        default: 0.5

    outputs:
      detection_result:
        type: "map"
        fields:
          - detected: boolean
          - confidence: float
          - primary_technique: technique
          - technique_matches: list
          - recommendations: list

  behavior:
    success_criteria:
      - "Detection completes within 500ms"
      - "Confidence calculation is accurate"
      - "Recommendations are actionable"

    error_handling:
      timeout: "Return partial results with warning"
      invalid_content: "Return error with guidance"
      rate_limited: "Return rate limit error with retry-after"

    safety_measures:
      - "All operations pass through Safety.Gate"
      - "Results wrapped in DIL envelope"
      - "Audit trail maintained"

  doctrine:
    enforcement:
      doctrine: "no-mercy-no-doubts"
      version: "2.0.0"
      compliance: "mandatory"

    nabla:
      axioms_enforced:
        - "signal_plurality"
        - "provenance_mandatory"
      confidence_threshold: 0.5

  performance:
    latency:
      p50: "50ms"
      p95: "200ms"
      p99: "500ms"
    throughput: "100 requests/minute"

  monitoring:
    telemetry_events:
      - "prismatic_manipulation.detection.start"
      - "prismatic_manipulation.detection.stop"
      - "prismatic_manipulation.detection.exception"
    metrics:
      - "detection_count"
      - "positive_rate"
      - "average_confidence"
      - "latency_histogram"
```

## Usage Examples

### Basic Detection

```elixir
{:ok, result} = PrismaticManipulation.detect("Buy now! Only 3 left! Don't miss out!")

# Result:
# %{
#   detected: true,
#   confidence: 0.78,
#   primary_technique: %{name: "Artificial Urgency", category: :emotional},
#   technique_matches: [...],
#   recommendations: ["Take time before deciding", ...]
# }
```

### Category-Specific Detection

```elixir
{:ok, result} = PrismaticManipulation.detect(content,
  categories: [:emotional, :cognitive],
  min_confidence: 0.7
)
```

### Batch Detection

```elixir
contents = ["content1", "content2", "content3"]
{:ok, results} = PrismaticManipulation.detect_batch(contents)
```

## Integration with Platform

This agent integrates with:
- **Content Moderation**: Flags manipulative content
- **User Protection**: Alerts users to manipulation attempts
- **Research**: Provides detection data for analysis
- **Incident Response**: Initial detection for forensic investigation

## Related Agents

- manipulation-protection.agent.md
- manipulation-research.agent.md
- manipulation-forensics.agent.md
- content-safety.agent.md

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
