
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

**MANDATORY FIRST ACTION** (binding for `/epistemic-enforcement`):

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


# Epistemic Enforcement Commands

**Command Group**: `epistemic-enforcement`
**Version**: 1.0.0
**Domain**: `epistemic-verification`
**Status**: `production`
**Agent**: `epistemic-contract-enforcer`

---

## Command Specification

```yaml
command-spec:
  group: "epistemic-enforcement"
  version: "1.0.0"
  domain: "epistemic-verification"
  status: "production"
  description: "Commands for enforcing epistemic contract integrity across the platform"

  authority:
    level: "platform-wide"
    enforcement: "blocking"
    bypass: "none"

  integration:
    agent: "epistemic-contract-enforcer"
    mix_task: "mix epistemic.enforce_contracts"
    trinity_gate_layer: 12
    ci_cd_phase: 11

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

---

## Commands

### 1. `/epistemic-status`

**Purpose**: Display current epistemic enforcement status and platform health

**Usage**:
```
/epistemic-status [--detailed] [--format=human|json]
```

**Authority**: Universal

**Implementation**:
```bash
mix epistemic.enforce_contracts --recent --format=human
```

**Output Example**:
```
📊 EPISTEMIC ENFORCEMENT STATUS
===============================
Total Verdicts (24h): 47
Passed: 45 (95.7%)
Failed: 2 (4.3%)
Violations: 8 total

Top Violation Types:
  evidence_count_threshold: 3
  source_diversity: 2
  confidence_bounds: 2
  temporal_consistency: 1

Last Batch: 2026-02-28 10:30:00 UTC
System Health: 🟢 HEALTHY
```

**Options**:
- `--detailed`: Include per-verdict breakdown
- `--format=json`: Machine-readable output

---

### 2. `/epistemic-enforce`

**Purpose**: Manual enforcement on specific verdict

**Usage**:
```
/epistemic-enforce <verdict_id> [--level=strict|standard|permissive] [--format=human|json]
```

**Authority**: Operator+

**Validation**:
- Verdict ID must exist
- User must have operator+ privileges

**Implementation**:
```elixir
# Direct enforcement call
verdict = load_verdict(verdict_id)
artifacts = load_verdict_artifacts(verdict_id)
assertions = load_verdict_assertions(verdict_id)

case VerdictArtifactEnforcer.enforce(verdict,
  artifacts: artifacts,
  assertions: assertions,
  level: enforcement_level
) do
  {:ok, result} -> format_success_response(result)
  {:error, result} -> format_failure_response(result)
end
```

**Output Example**:
```
✅ VERDICT ENFORCEMENT COMPLETE
Verdict ID: tb_20260228_001234_abc123
Status: PASSED
Enforcement Level: standard
Checks Run: 9
Violations: 0
Duration: 87ms
```

---

### 3. `/epistemic-batch`

**Purpose**: Batch enforcement with scope control

**Usage**:
```
/epistemic-batch --scope=<recent|all> [--level=standard] [--max-concurrency=5] [--format=human|json|junit]
```

**Authority**: Operator+

**Implementation**:
```bash
mix epistemic.enforce_contracts --${scope} --level=${level} --max-concurrency=${concurrency} --format=${format}
```

**Options**:
- `--scope`: `recent` (24h) or `all` verdicts
- `--level`: Enforcement level (default: `standard`)
- `--max-concurrency`: Parallel workers (default: `5`)
- `--format`: Output format

**Progress Display**:
```
🔬 BATCH EPISTEMIC ENFORCEMENT
==============================
Scope: recent (24 hours)
Level: standard
Concurrency: 5

Loading verdicts... ✓ Found 47 verdicts
Enforcing contracts...
Progress: 10/47 (21%)
Progress: 25/47 (53%)
Progress: 47/47 (100%)

📊 RESULTS SUMMARY
Total: 47 | Passed: 45 | Failed: 2 | Duration: 2.3s
```

---

### 4. `/epistemic-health`

**Purpose**: Comprehensive platform epistemic health assessment

**Usage**:
```
/epistemic-health [--timeframe=24h|7d|30d] [--detailed]
```

**Authority**: Universal

**Implementation**:
```elixir
# Multi-faceted health analysis
%{
  overall_health: assess_overall_health(),
  recent_trends: analyze_trends(timeframe),
  violation_patterns: detect_patterns(),
  quality_metrics: calculate_quality_metrics(),
  recommendations: generate_recommendations()
}
```

**Output Example**:
```
🏥 EPISTEMIC HEALTH ASSESSMENT
==============================
Overall Status: 🟢 HEALTHY (Score: 94/100)
Timeframe: Last 24 hours

📈 TRENDS
Verdict Volume: 47 (+12% vs yesterday)
Pass Rate: 95.7% (+2.1% vs yesterday)
Avg Confidence: 0.83 (stable)

🔍 VIOLATION ANALYSIS
Total Violations: 8 (-3 vs yesterday)
Critical: 0 | Error: 2 | Warning: 4 | Info: 2

Top Issues:
1. Evidence Count Threshold (3 verdicts)
2. Source Diversity (2 verdicts)

💡 RECOMMENDATIONS
- Monitor autoevolve implementations for evidence sufficiency
- Increase source diversity requirements for high-confidence OSINT
```

---

### 5. `/epistemic-violations`

**Purpose**: Query and analyze recent violations

**Usage**:
```
/epistemic-violations [--severity=critical|error|warning|info] [--type=<check_name>] [--timeframe=24h|7d] [--limit=10]
```

**Authority**: Operator+

**Filters**:
- `--severity`: Filter by violation severity
- `--type`: Filter by specific check (e.g., `evidence_count_threshold`)
- `--timeframe`: Time range for violations
- `--limit`: Maximum results to display

**Output Example**:
```
⚠️  RECENT VIOLATIONS (Last 24h)
================================
Found 8 violations matching criteria

ERROR | evidence_count_threshold
Verdict: ae_20260228_001122_xyz789 (autoevolve)
Message: High-confidence verdict (0.92) requires at least 2 evidence items, got 1
Time: 2026-02-28 09:45:23 UTC

WARNING | source_diversity
Verdict: os_20260228_001055_abc456 (osint)
Message: High-confidence verdict has only 1 source(s), recommend 2+
Time: 2026-02-28 09:12:15 UTC

[... additional violations ...]
```

---

### 6. `/epistemic-trends`

**Purpose**: Analyze long-term epistemic quality trends

**Usage**:
```
/epistemic-trends [--timeframe=7d|30d|90d] [--breakdown=daily|weekly] [--format=text|chart]
```

**Authority**: Universal

**Analysis**:
- Verdict volume trends
- Pass rate evolution
- Violation pattern changes
- Confidence distribution shifts
- Component-specific trends (Trinity, OSINT, Autoevolve, LLM)

**Output Example**:
```
📊 EPISTEMIC TRENDS (Last 30 days)
==================================

📈 VOLUME TRENDS
Week 1: 295 verdicts (avg: 42/day)
Week 2: 312 verdicts (avg: 44/day) ↗️ +5.8%
Week 3: 289 verdicts (avg: 41/day) ↘️ -7.4%
Week 4: 334 verdicts (avg: 48/day) ↗️ +15.6%

✅ QUALITY TRENDS
Pass Rate: 94.2% → 96.1% → 95.8% → 97.3% ↗️ +3.1%

🔍 VIOLATION TRENDS
evidence_count_threshold: 12 → 8 → 6 → 4 ↘️ -67%
source_diversity: 15 → 18 → 14 → 12 ↘️ -20%

💡 INSIGHTS
- Autoevolve implementations showing improvement in evidence collection
- OSINT assessments need better source diversity
- Trinity Bridge maintaining excellent compliance
```

---

### 7. `/epistemic-audit`

**Purpose**: Comprehensive audit trail analysis

**Usage**:
```
/epistemic-audit <verdict_id|batch_id> [--include-artifacts] [--include-assertions] [--format=detailed|summary]
```

**Authority**: Admin+

**Analysis**:
- Complete evidence chain reconstruction
- Artifact integrity verification
- Assertion linkage validation
- Temporal consistency analysis
- Provenance chain tracking

**Output Example**:
```
🔍 EPISTEMIC AUDIT REPORT
========================
Verdict ID: tb_20260228_001234_abc123
Type: epistemic_claim_verification (Trinity Bridge)
Decision: accept | Confidence: 0.85
Created: 2026-02-28 09:30:15 UTC

🔗 EVIDENCE CHAIN
├── Evidence Item 1: kuzu_result
│   ├── Data: {nodes: 3, edges: 5, valid: true}
│   └── Timestamp: 2026-02-28 09:29:45 UTC ✓
├── Evidence Item 2: prolog_result
│   ├── Data: {consistent: true, proofs: 2}
│   └── Timestamp: 2026-02-28 09:29:50 UTC ✓
└── Evidence Item 3: lean4_result
    ├── Data: {proof_valid: true, theorem: "claim"}
    └── Timestamp: 2026-02-28 09:30:05 UTC ✓

🗄️  ARTIFACTS (3 total)
✓ artifact_kuzu_001: SHA256 verified, content intact
✓ artifact_prolog_002: SHA256 verified, content intact
✓ artifact_lean4_003: SHA256 verified, content intact

🔗 ASSERTIONS (2 total)
✓ consistency_assertion: Links to artifact_kuzu_001
✓ proof_validity_assertion: Links to artifact_lean4_003

✅ AUDIT RESULT: COMPLIANT
All evidence properly linked and verified.
```

---

## Integration Examples

### Pre-commit Hook Integration

```bash
#!/bin/bash
# .githooks/pre-commit-quality-protection

# Phase 11: Epistemic Verification
echo "🔬 Phase 11: Running Epistemic Verification..."

# Use the AIAD command for consistency
/epistemic-batch --scope=recent --level=standard --format=json > epistemic_results.json

if [ $? -ne 0 ]; then
    echo "❌ Epistemic contract violations detected"
    echo "Run '/epistemic-violations --severity=error' for details"
    exit 1
fi

echo "✅ Phase 11: Epistemic verification passed"
```

### GitLab CI Integration

```yaml
# .gitlab-ci/epistemic-verification.yml
epistemic_verification:
  stage: verification
  script:
    - /epistemic-batch --scope=all --level=strict --format=junit --output-file=results.xml
  artifacts:
    reports:
      junit: results.xml
    when: always
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
```

### Monitoring Dashboard Integration

```javascript
// Dashboard widget for epistemic health
const EpistemicHealthWidget = {
  async loadData() {
    const response = await fetch('/api/aiad/commands/epistemic-health?format=json');
    return response.json();
  },

  render(data) {
    return `
      <div class="epistemic-health-widget">
        <h3>Epistemic Health</h3>
        <div class="health-score ${data.status.toLowerCase()}">
          ${data.overall_health}/100
        </div>
        <div class="metrics">
          <div>Pass Rate: ${data.pass_rate}%</div>
          <div>Violations: ${data.violations_24h}</div>
        </div>
      </div>
    `;
  }
};
```

---

## Error Handling

### Command Error Responses

```json
{
  "success": false,
  "error": {
    "code": "ENFORCEMENT_FAILED",
    "message": "Contract enforcement failed with 3 critical violations",
    "details": {
      "verdict_id": "tb_20260228_001234_abc123",
      "violations": [
        {
          "check": "confidence_bounds",
          "severity": "critical",
          "message": "Confidence -0.1 is below minimum 0.0"
        }
      ]
    },
    "recommendations": [
      "Review verdict creation logic for confidence calculation",
      "Ensure all confidence values are properly validated"
    ]
  }
}
```

### Recovery Actions

1. **Command Timeout**: Retry with increased timeout
2. **Service Unavailable**: Queue command for later execution
3. **Invalid Arguments**: Return helpful usage information
4. **Permission Denied**: Guide user to proper authorization
5. **Violation Overflow**: Implement pagination for large violation sets

---

## Performance & Scalability

### Command Performance Targets

| Command | Target Response Time | Concurrent Users |
|---------|---------------------|------------------|
| `/epistemic-status` | <500ms | 50+ |
| `/epistemic-enforce` | <2s | 10+ |
| `/epistemic-batch` | <30s (100 verdicts) | 5+ |
| `/epistemic-health` | <1s | 20+ |
| `/epistemic-violations` | <800ms | 15+ |

### Optimization Strategies

- **Caching**: Cache recent enforcement results for 5 minutes
- **Pagination**: Limit large result sets with `--limit` parameter
- **Parallel Processing**: Use `--max-concurrency` for batch operations
- **Circuit Breaker**: Fail-fast when enforcement service is down

---

## Testing

### Command Testing Examples

```bash
# Test basic status command
/epistemic-status --format=json | jq '.summary.total'

# Test enforcement on known verdict
/epistemic-enforce tb_20260228_test_001234 --level=strict

# Test batch with small scope
/epistemic-batch --scope=recent --level=permissive --max-concurrency=2

# Test health with specific timeframe
/epistemic-health --timeframe=7d --detailed

# Test violation filtering
/epistemic-violations --severity=critical --timeframe=24h --limit=5
```

---

This command suite provides comprehensive epistemic contract enforcement capabilities integrated seamlessly with the platform's AIAD system and supporting all major operational workflows.