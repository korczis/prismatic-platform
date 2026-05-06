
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

**MANDATORY FIRST ACTION** (binding for `/enforce-compression`):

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


# /enforce-compression - MANDATORY Context Compression Command

**Command**: `/enforce-compression` **Agent**: `context-compression-enforcer` **Category**:
mandatory-enforcement **Priority**: SUPREME (P0) **Authority**: UNIVERSAL_ENFORCEMENT

## Description

**MANDATORY** enforcement of automatic context compression across ALL AI providers through AIAD
standard integration. This command ensures 100% compliance with context compression requirements and
BLOCKS operations that don't meet compression standards.

## Command Specification

`command-spec yaml command-spec: id: "enforce-compression" name: "/enforce-compression" version: "1.0.0" agent: "context-compression-enforcer" invocation: prefix: "/" argument_hint: "[ACTION: enable|validate|enforce|emergency] [SCOPE: provider|session|universal] [OPTIONS]" model: "claude-opus-4.5" tools: [Read, Write, Edit, Bash, Grep, Glob, Task, TodoWrite] authority: "UNIVERSAL_ENFORCEMENT" mandatory: true parameters: - name: "action" position: 1 required: true type: "string" enum: ["enable", "validate", "enforce", "emergency", "status"] description: "Enforcement action to execute" - name: "scope" position: 2 required: false type: "string" default: "universal" enum: ["provider", "session", "universal", "claude", "gemini", "zed", "aide"] description: "Scope of enforcement (provider-specific or universal)" - name: "options" position: 3 required: false type: "string" description: "Additional options: --force, --emergency, --validate-only, --dry-run" metadata: category: "mandatory-enforcement" priority: "SUPREME" source: ".aiad/commands/enforce-compression.cmd.md" created_at: "2025-12-06T00:00:00Z" aiad_version: "2.0.0" authority: "UNIVERSAL_ENFORCEMENT" mandatory: true self_enforced: true`

## Enforcement Actions

### 1. Enable Enforcement

**Command**: `/enforce-compression enable [scope]`

**Purpose**: Activate mandatory compression enforcement across specified scope

**Examples**:

```bash
# Enable universal enforcement (ALL providers)
/enforce-compression enable universal

# Enable for specific provider
/enforce-compression enable claude
/enforce-compression enable gemini
/enforce-compression enable zed

# Enable with force (override existing settings)
/enforce-compression enable universal --force

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

**Actions Performed**: - ✅ Updates AIAD manifest with compression requirements - ✅ Modifies
bootstrap protocol to include compression enforcement - ✅ Enhances provider adapters with
compression hooks - ✅ Installs compression validation gates - ✅ Enables real-time compression
monitoring

**Output**:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🛡️  AIAD COMPRESSION ENFORCEMENT ENABLED
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📋 ENFORCEMENT CONFIGURATION:
────────────────────────────────────────────────────
Scope: universal (ALL AI providers)
Policy: ZERO_TOLERANCE
Authority: SUPREME_COMMAND

🎯 ENFORCEMENT RULES:
────────────────────────────────────────────────────
✅ BLOCK save operations without compression
✅ Minimum ratio: 5:1 (contexts >50KB)
✅ Retention threshold: ≥85%
✅ Performance limit: ≤3000ms
✅ Decompression integrity: 100%

🔧 PROVIDER COVERAGE:
────────────────────────────────────────────────────
✅ Claude Code: Mycelial context integration
✅ Gemini: Adapter-based enforcement
✅ Zed: Extension-based enforcement
✅ Aide: Standard AIAD enforcement
✅ ALL AIAD Providers: Universal coverage

⚡ STATUS: ENFORCEMENT ACTIVE
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### 2. Validate Enforcement

**Command**: `/enforce-compression validate [scope]`

**Purpose**: Validate current compression enforcement status and compliance

**Examples**:

```bash
# Validate universal enforcement
/enforce-compression validate universal

# Validate specific provider
/enforce-compression validate claude

# Validate with detailed report
/enforce-compression validate universal --detailed
```

**Validation Checks**: - ✅ AIAD manifest compression configuration - ✅ Bootstrap protocol
integration status - ✅ Provider adapter enhancement verification - ✅ Compression validation gates
functionality - ✅ Real-time monitoring system status - ✅ Cross-provider coordination capability

**Output**:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🔍 COMPRESSION ENFORCEMENT VALIDATION
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📊 COMPLIANCE REPORT:
────────────────────────────────────────────────────
AIAD Manifest: ✅ Configured (compression mandatory)
Bootstrap Protocol: ✅ Active (enforcement phase 0)
Quality Gates: ✅ Operational (4 gates active)
Provider Coverage: ✅ 100% (5/5 providers)
Monitoring: ✅ Real-time (telemetry active)

🎯 ENFORCEMENT METRICS:
────────────────────────────────────────────────────
Operations Compressed: 847/847 (100%)
Compliance Rate: 100% (zero violations)
Average Ratio: 8.2:1
Average Retention: 89.3%
Average Processing: 1.8ms

🛡️ QUALITY GATES STATUS:
────────────────────────────────────────────────────
✅ Compression Ratio: PASSING (≥5:1)
✅ Information Retention: PASSING (≥85%)
✅ Performance: PASSING (≤3000ms)
✅ Decompression Integrity: PASSING (100%)

⚡ OVERALL STATUS: FULLY COMPLIANT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### 3. Immediate Enforcement

**Command**: `/enforce-compression enforce [scope]`

**Purpose**: Immediately enforce compression on current session and validate all operations

**Examples**:

```bash
# Immediate universal enforcement
/enforce-compression enforce universal

# Force enforcement with emergency compression
/enforce-compression enforce universal --emergency

# Enforce with validation only (no blocking)
/enforce-compression enforce universal --validate-only
```

**Immediate Actions**: - ✅ Scans current session for uncompressed contexts - ✅ Applies mandatory
compression to all contexts >50KB - ✅ Validates all compressed contexts against AIAD requirements -
✅ Updates provider configurations for immediate compliance - ✅ Activates emergency protocols if
oversized contexts found

**Output**:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⚡ IMMEDIATE COMPRESSION ENFORCEMENT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

🔍 CONTEXT SCAN RESULTS:
────────────────────────────────────────────────────
Total Contexts: 23
Requiring Compression: 8
Already Compressed: 15
Oversized (Emergency): 2

⚡ COMPRESSION OPERATIONS:
────────────────────────────────────────────────────
✅ context-2025-12-06.md: 127KB → 12.7KB (10:1, 87.2%)
✅ session-archive.md: 89KB → 17.8KB (5:1, 91.5%)
🚨 oversized-context.md: 245KB → 12.3KB (20:1, 82.1%) [EMERGENCY]
✅ technical-docs.md: 76KB → 15.2KB (5:1, 89.8%)
... (4 more operations)

🛡️ COMPLIANCE VALIDATION:
────────────────────────────────────────────────────
Compression Ratios: ✅ ALL ≥5:1
Information Retention: ✅ ALL ≥85%
Processing Performance: ✅ ALL ≤3000ms
Decompression Integrity: ✅ ALL 100%

⚡ ENFORCEMENT COMPLETE: 100% COMPLIANT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### 4. Emergency Compression

**Command**: `/enforce-compression emergency [scope]`

**Purpose**: Emergency compression for critical situations (oversized contexts, system overload)

**Examples**:

```bash
# Emergency universal compression
/enforce-compression emergency universal

# Emergency compression for specific context
/enforce-compression emergency session --context "oversized-file.md"

# Emergency with maximum compression
/enforce-compression emergency universal --max-compression
```

**Emergency Protocols**: - 🚨 **Immediate Action**: Compress ALL contexts regardless of size - 🚨
**Maximum Compression**: Use extreme compression (20:1) for oversized content - 🚨 **Performance
Override**: Allow longer processing times for emergency - 🚨 **Retention Relaxation**: Accept 80%
retention for critical size reduction - 🚨 **Parallel Processing**: Use all available compression
resources

**Output**:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🚨 EMERGENCY COMPRESSION PROTOCOL ACTIVATED
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

⚡ EMERGENCY STATUS:
────────────────────────────────────────────────────
Trigger: OVERSIZED_CONTEXTS_DETECTED
Threat Level: HIGH
Protocol: MAXIMUM_COMPRESSION
Authority: EMERGENCY_OVERRIDE

🚨 EMERGENCY OPERATIONS:
────────────────────────────────────────────────────
✅ massive-context.md: 1.2MB → 60KB (20:1, 81.2%) [EMERGENCY]
✅ giant-session.md: 890KB → 44.5KB (20:1, 80.7%) [EMERGENCY]
✅ oversized-log.md: 2.3MB → 115KB (20:1, 82.1%) [EMERGENCY]
⚡ Processing time: 4.2s (emergency tolerance)

🛡️ EMERGENCY VALIDATION:
────────────────────────────────────────────────────
Size Reduction: 4.39MB → 219.5KB (20:1 overall)
Retention: 81.3% (emergency acceptable)
System Relief: CRITICAL → STABLE
Memory Usage: 95% → 23%

🚨 EMERGENCY RESOLVED: SYSTEM STABILIZED
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

### 5. Status Check

**Command**: `/enforce-compression status [scope]`

**Purpose**: Real-time status of compression enforcement across all systems

**Examples**:

```bash
# Universal status check
/enforce-compression status universal

# Provider-specific status
/enforce-compression status claude

# Detailed status with metrics
/enforce-compression status universal --detailed
```

**Status Information**: - 📊 Current enforcement configuration - 📊 Provider-specific compliance
status - 📊 Real-time compression metrics - 📊 Quality gate status - 📊 Emergency protocol status - 📊
Performance monitoring data

## Advanced Options

### Force Operations

```bash
# Force enable enforcement (override existing)
/enforce-compression enable universal --force

# Force validation (ignore cache)
/enforce-compression validate universal --force

# Force emergency (override safety checks)
/enforce-compression emergency universal --force
```

### Dry Run Mode

```bash
# Preview enforcement changes
/enforce-compression enable universal --dry-run

# Preview compression operations
/enforce-compression enforce universal --dry-run

# Preview emergency protocols
/enforce-compression emergency universal --dry-run
```

### Validation Only

```bash
# Validate without enforcing
/enforce-compression enforce universal --validate-only

# Emergency assessment without action
/enforce-compression emergency universal --validate-only
```

### Provider-Specific Operations

```bash
# Claude-specific enforcement
/enforce-compression enable claude
/enforce-compression validate claude --mycelial-check

# Gemini-specific enforcement
/enforce-compression enable gemini --adapter-mode

# Zed-specific enforcement
/enforce-compression enable zed --extension-mode
```

## Integration with AIAD Ecosystem

### 1. Manifest Integration

**Automatically Updates**: `.aiad/manifest.toml`

```toml
[compression_enforcement]
enabled = true
mandatory = true
authority = "SUPREME_COMMAND"
universal_coverage = true
```

### 2. Bootstrap Integration

**Automatically Enhances**: `.aiad/bootstrap.md`

```yaml
compression_enforcement_phase:
  priority: 0  # HIGHEST PRIORITY
  mandatory: true
  universal_scope: true
```

### 3. Provider Adapter Enhancement

**Automatically Modifies**: - `.aiad/providers/claude/adapter.yaml` -
`.aiad/providers/gemini/adapter.yaml` - `.aiad/providers/zed/adapter.yaml` - All AIAD provider
adapters

### 4. Universal Command Integration

**Enhances ALL AIAD Commands**: - Adds compression enforcement hooks - Enables automatic validation
- Implements emergency protocols - Ensures universal compliance

## Quality Gates Integration

### Pre-Execution Gates

```yaml
pre_execution_gates:
  compression_capability_check: "MANDATORY"
  provider_compliance_validation: "MANDATORY"
  emergency_protocol_readiness: "MANDATORY"
```

### Post-Execution Gates

```yaml
post_execution_gates:
  compression_ratio_validation: "≥5:1"
  information_retention_check: "≥85%"
  performance_compliance: "≤3000ms"
  decompression_integrity: "100%"
```

### Emergency Gates

```yaml
emergency_gates:
  oversized_context_detection: "AUTO_TRIGGER"
  system_overload_response: "IMMEDIATE"
  cross_provider_failure_recovery: "AUTOMATIC"
```

## Monitoring and Telemetry

### Real-Time Metrics

```elixir
# Automatic telemetry emission
:telemetry.execute(
  [:aiad, :compression, :enforcement],
  %{
    operations_enforced: operations_count,
    compliance_rate: compliance_percentage,
    average_ratio: average_compression_ratio,
    average_retention: average_retention_percentage
  },
  %{
    provider: ai_provider,
    scope: enforcement_scope,
    emergency_triggered: emergency_status
  }
)
```

### Performance Monitoring

```yaml
performance_metrics:
  compression_time_percentiles: [p50, p95, p99]
  retention_distribution: "histogram"
  ratio_achievement_rate: "percentage"
  failure_rate: "per_operation"
  recovery_time: "automatic_recovery"
```

### Alerting System

```yaml
alerts:
  compliance_violation:
    threshold: "any_violation"
    action: "IMMEDIATE_BLOCK"
    escalation: "EMERGENCY_PROTOCOL"

  performance_degradation:
    threshold: ">5000ms"
    action: "ASYNC_COMPRESSION"
    escalation: "ALTERNATIVE_PROVIDER"

  emergency_trigger:
    threshold: ">100KB_context"
    action: "AUTOMATIC_EMERGENCY"
    escalation: "SYSTEM_PROTECTION"
```

## Error Handling and Recovery

### Compression Failures

```yaml
compression_failure_recovery:
  level_1: "RETRY_WITH_HIGHER_COMPRESSION"
  level_2: "FALLBACK_TO_BASIC_COMPRESSION"
  level_3: "EMERGENCY_COMPRESSION_OVERRIDE"
  level_4: "MANUAL_INTERVENTION_REQUIRED"
```

### Provider Failures

```yaml
provider_failure_recovery:
  detection: "AUTOMATIC_HEALTH_CHECKS"
  response: "FALLBACK_TO_ALTERNATIVE_PROVIDER"
  coordination: "CROSS_PROVIDER_SYNC"
  restoration: "AUTOMATIC_WHEN_AVAILABLE"
```

### System Overload

```yaml
system_overload_recovery:
  detection: "REAL_TIME_RESOURCE_MONITORING"
  response: "EMERGENCY_COMPRESSION_PROTOCOLS"
  load_balancing: "DISTRIBUTE_ACROSS_PROVIDERS"
  recovery: "GRADUAL_PERFORMANCE_RESTORATION"
```

## Related Commands and Agents

### Related Commands - `/compress` - Direct compression operations - `/orchestrate` - Orchestration
with compression - `/archer-supreme` - Supreme command with compression - `/evolve` - Evolution with
compression enforcement

### Related Agents - `context-compression-enforcer` - This agent (primary) - `compressor` - Core
compression engine - `context-preservation-specialist` - Context management - `mycelial-context` -
Claude-specific implementation

### Integration Commands - All AIAD commands automatically enhanced with compression - Universal
command hooks for compression validation - Emergency command protocols for oversized contexts

---

**ENFORCEMENT AUTHORITY**: SUPREME COMMAND - Universal AI Provider Coverage **COMPLIANCE
REQUIREMENT**: MANDATORY - Zero Tolerance Policy **IMPLEMENTATION STATUS**: Production Ready -
Cross-Provider Validated **EMERGENCY CAPABILITY**: Full Emergency Protocol Suite with Automatic
Recovery

---

**Metadata**: - **Created**: 2025-12-06 (ARCHER SUPREME Mission) - **AIAD Version**: 2.0.0 -
**Authority**: UNIVERSAL_ENFORCEMENT - **Status**: MANDATORY PRODUCTION DEPLOYMENT -
**Self-Enforced**: Yes (this command enforces its own compression) - **Cross-Provider**: Yes
(Claude, Gemini, Zed, Aide, all AIAD providers)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
