# Session Compression Pipeline

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Pipeline**: `session-compression`
**Version**: 1.0.0
**Classification**: STRATEGIC | AUTOMATION | INTELLIGENCE
**Created**: 2025-12-11

## Overview

Multi-stage pipeline for intelligent session context compression with pattern detection, knowledge extraction, and cross-session intelligence integration. Designed for scheduled execution and batch processing of session contexts.

## Pipeline Specification

```pipeline-spec yaml
pipeline-spec:
  id: "session-compression"
  name: "Session Compression Pipeline"
  version: "1.0.0"
  description: "Automated session context compression with pattern detection and knowledge integration"
  category: "session-management"
  priority: "P1"

  trigger:
    type: "scheduled"
    schedule:
      cron: "0 3 * * *"  # Daily at 3 AM
      timezone: "UTC"
    manual:
      command: "/session-compress"
      agent: "session-compressor-specialist"
    event:
      topic: "mcp:session:archive-ready"

  stages:
    - id: "discovery"
      name: "Session Discovery"
      timeout_ms: 30000
      actions:
        - type: "glob-files"
          params:
            pattern: ".claude/session-context/*.md"
            exclude: ["LATEST_SESSION.md", "*-compressed.md"]
          output_var: "ALL_SESSIONS"

        - type: "execute-command"
          params:
            command: "ls -t .claude/session-context/*.md | head -1"
          output_var: "LATEST_SESSION"

    - id: "analysis"
      name: "Session Analysis"
      timeout_ms: 60000
      depends_on: ["discovery"]
      actions:
        - type: "parallel"
          items_var: "ALL_SESSIONS"
          max_concurrency: 4
          action:
            type: "analyze-session"
            params:
              calculate_age: true
              detect_importance: true
              assess_knowledge_value: true
              count_references: true
            output_var: "SESSION_ANALYSIS"

        - type: "conditional"
          condition: "SESSION_ANALYSIS.count > 0"
          then:
            - type: "display-message"
              params:
                message: "Analyzed {SESSION_ANALYSIS.count} sessions for compression"
          else:
            - type: "abort"
              params:
                reason: "No sessions found for compression"

    - id: "categorization"
      name: "Compression Categorization"
      timeout_ms: 30000
      depends_on: ["analysis"]
      actions:
        - type: "categorize-sessions"
          params:
            input_var: "SESSION_ANALYSIS"
            rules:
              - condition: "age_days < 7"
                action: "skip"
                reason: "Too recent"
              - condition: "age_days >= 7 AND age_days < 30"
                level: "light"
              - condition: "age_days >= 30 AND age_days < 60"
                level: "medium"
              - condition: "age_days >= 60 AND age_days < 90"
                level: "heavy"
              - condition: "age_days >= 90"
                level: "extreme"
              - condition: "knowledge_value >= 8.0"
                level: "intelligence"
                override: true
          output_var: "COMPRESSION_PLAN"

    - id: "pattern-extraction"
      name: "Cross-Session Pattern Extraction"
      timeout_ms: 120000
      depends_on: ["analysis"]
      parallel: true
      actions:
        - type: "detect-patterns"
          params:
            sessions_var: "SESSION_ANALYSIS"
            pattern_types:
              - "success_patterns"
              - "quality_debt_patterns"
              - "agent_deployment_patterns"
              - "technical_achievement_patterns"
              - "decision_patterns"
            min_confidence: 0.7
          output_var: "DETECTED_PATTERNS"

        - type: "deduplicate-patterns"
          params:
            patterns_var: "DETECTED_PATTERNS"
            against: ".claude/pattern-library/"
          output_var: "NEW_PATTERNS"

    - id: "compression"
      name: "Intelligent Compression"
      timeout_ms: 300000
      depends_on: ["categorization", "pattern-extraction"]
      actions:
        - type: "batch-compress"
          params:
            plan_var: "COMPRESSION_PLAN"
            patterns_var: "NEW_PATTERNS"
            options:
              min_retention: 85
              preserve_patterns: true
              generate_restoration: true
              integrate_knowledge: true
            parallel: true
            max_workers: 4
          output_var: "COMPRESSION_RESULTS"

    - id: "validation"
      name: "Compression Validation"
      timeout_ms: 60000
      depends_on: ["compression"]
      actions:
        - type: "validate-compressions"
          params:
            results_var: "COMPRESSION_RESULTS"
            checks:
              - "retention_threshold"
              - "restoration_integrity"
              - "pattern_preservation"
              - "cross_reference_validity"
          output_var: "VALIDATION_RESULTS"

        - type: "conditional"
          condition: "VALIDATION_RESULTS.failures > 0"
          then:
            - type: "alert"
              params:
                level: "warning"
                message: "{VALIDATION_RESULTS.failures} compressions failed validation"
            - type: "rollback-failed"
              params:
                results_var: "COMPRESSION_RESULTS"
                validation_var: "VALIDATION_RESULTS"

    - id: "knowledge-integration"
      name: "Knowledge Graph Integration"
      timeout_ms: 60000
      depends_on: ["validation"]
      actions:
        - type: "integrate-knowledge"
          params:
            compressions_var: "COMPRESSION_RESULTS"
            patterns_var: "NEW_PATTERNS"
            targets:
              - knowledge_graph
              - pattern_library
              - decision_registry
              - achievement_catalog
          output_var: "INTEGRATION_RESULTS"

        - type: "update-session-registry"
          params:
            compressions_var: "COMPRESSION_RESULTS"
            add_compressed_refs: true
            update_cross_references: true

    - id: "reporting"
      name: "Report Generation"
      timeout_ms: 30000
      depends_on: ["knowledge-integration"]
      actions:
        - type: "generate-report"
          params:
            template: "session-compression-report"
            data:
              discovery: "ALL_SESSIONS"
              analysis: "SESSION_ANALYSIS"
              plan: "COMPRESSION_PLAN"
              patterns: "NEW_PATTERNS"
              results: "COMPRESSION_RESULTS"
              validation: "VALIDATION_RESULTS"
              integration: "INTEGRATION_RESULTS"
            output_path: ".claude/reports/session-compression/{date}-daily-report.md"
          output_var: "REPORT_PATH"

        - type: "broadcast"
          params:
            topic: "mcp:session:compression-complete"
            payload:
              sessions_compressed: "COMPRESSION_RESULTS.success_count"
              patterns_detected: "NEW_PATTERNS.count"
              knowledge_contributions: "INTEGRATION_RESULTS.count"
              report_path: "REPORT_PATH"

    - id: "cleanup"
      name: "Archive and Cleanup"
      timeout_ms: 60000
      depends_on: ["reporting"]
      optional: true
      condition: "COMPRESSION_PLAN.archive_enabled"
      actions:
        - type: "archive-originals"
          params:
            compressions_var: "COMPRESSION_RESULTS"
            archive_path: ".claude/archive/sessions/"
            compress_archive: true
            retention_days: 365

        - type: "cleanup-temp"
          params:
            paths:
              - ".claude/temp/compression/"
              - ".claude/temp/patterns/"

  quality_gates:
    stage_gates:
      discovery:
        - "At least 1 session file found"
      analysis:
        - "All sessions analyzed successfully"
      compression:
        - "Compression success rate >= 95%"
        - "Average retention >= 85%"
      validation:
        - "Validation pass rate >= 90%"
      integration:
        - "Knowledge integration success"

    pipeline_gates:
      - "Zero critical failures"
      - "Report generated successfully"
      - "MCP broadcast successful"

  rollback:
    enabled: true
    strategy: "per-stage"
    triggers:
      - "Validation failure rate > 10%"
      - "Critical stage failure"
      - "Manual abort"
    actions:
      - "Restore original session files"
      - "Revert knowledge graph changes"
      - "Generate rollback report"

  notifications:
    on_success:
      - type: "mcp-broadcast"
        topic: "mcp:pipeline:session-compression:success"
      - type: "log"
        level: "info"

    on_failure:
      - type: "mcp-broadcast"
        topic: "mcp:pipeline:session-compression:failure"
      - type: "alert"
        level: "error"
        channels: ["slack", "email"]

    on_completion:
      - type: "telemetry"
        event: "[:prismatic, :pipeline, :session_compression, :completed]"

  metrics:
    tracked:
      - "sessions_discovered"
      - "sessions_compressed"
      - "patterns_detected"
      - "patterns_contributed"
      - "knowledge_contributions"
      - "compression_ratio_avg"
      - "retention_avg"
      - "processing_time_total"
      - "validation_pass_rate"

  integration:
    commands:
      - "/session-compress"
      - "/context-preserve"
      - "/evolve"
    agents:
      - "session-compressor-specialist"
      - "context-preservation-specialist"
      - "pattern-quality-analyst"
    workflows:
      - "context-preservation"
      - "quality-enforcement"
```

## Pipeline Stages

### Stage 1: Discovery

**Purpose**: Identify all session files eligible for compression

**Actions**:
1. Glob all session context files
2. Exclude already compressed files and latest session
3. Identify latest session for reference

**Output**: List of session file paths

### Stage 2: Analysis

**Purpose**: Analyze each session for compression planning

**Actions**:
1. Calculate session age in days
2. Detect session importance (mission type, achievements)
3. Assess knowledge value (patterns, decisions)
4. Count cross-references to other sessions

**Output**: Session analysis with metrics for each file

### Stage 3: Categorization

**Purpose**: Assign compression levels based on analysis

**Rules**:
| Age | Default Level | Override Condition |
|-----|---------------|-------------------|
| < 7 days | Skip | - |
| 7-30 days | Light | High knowledge value -> Intelligence |
| 30-60 days | Medium | High knowledge value -> Intelligence |
| 60-90 days | Heavy | High knowledge value -> Intelligence |
| > 90 days | Extreme | High knowledge value -> Intelligence |

**Output**: Compression plan with level assignments

### Stage 4: Pattern Extraction

**Purpose**: Detect patterns across sessions for intelligence

**Parallel Execution**: Runs alongside categorization

**Actions**:
1. Detect success patterns
2. Identify quality debt patterns
3. Extract agent deployment patterns
4. Catalog technical achievements
5. Document decision patterns
6. Deduplicate against existing pattern library

**Output**: List of new patterns to contribute

### Stage 5: Compression

**Purpose**: Execute intelligent compression

**Parallel Processing**: Up to 4 concurrent compressions

**Actions**:
1. Compress each session according to plan
2. Preserve detected patterns
3. Generate restoration instructions
4. Prepare knowledge graph contributions

**Output**: Compression results for each session

### Stage 6: Validation

**Purpose**: Ensure compression quality

**Checks**:
1. Retention threshold met (>=85%)
2. Restoration instructions complete
3. Patterns preserved correctly
4. Cross-references valid

**Rollback**: Failed compressions are automatically rolled back

### Stage 7: Knowledge Integration

**Purpose**: Integrate extracted knowledge into platform

**Targets**:
1. Knowledge graph updates
2. Pattern library contributions
3. Decision registry updates
4. Achievement catalog additions

**Actions**:
1. Integrate knowledge from successful compressions
2. Update session registry with compressed references
3. Maintain cross-reference integrity

### Stage 8: Reporting

**Purpose**: Generate comprehensive report

**Report Contents**:
- Discovery summary
- Analysis results
- Compression plan
- Pattern detection results
- Compression outcomes
- Validation results
- Knowledge integration summary

**Output**: Daily compression report

### Stage 9: Cleanup (Optional)

**Purpose**: Archive originals and clean temporary files

**Condition**: Only runs if archive_enabled is true

**Actions**:
1. Archive original session files
2. Compress archives with gzip
3. Clean temporary files

## Usage

### Scheduled Execution

Pipeline runs automatically daily at 3 AM UTC.

### Manual Execution

```bash
# Via command
/session-compress all auto --batch --parallel --report

# Via pipeline direct invocation
mix pipeline.run session-compression

# With custom options
mix pipeline.run session-compression --older-than 14 --archive
```

### Event-Triggered Execution

Pipeline can be triggered by MCP event:
```elixir
PrismaticMCP.broadcast("mcp:session:archive-ready", %{})
```

## Configuration

### Environment Variables

```bash
SESSION_COMPRESSION_ENABLED=true
SESSION_COMPRESSION_SCHEDULE="0 3 * * *"
SESSION_COMPRESSION_MIN_AGE_DAYS=7
SESSION_COMPRESSION_ARCHIVE_ENABLED=true
SESSION_COMPRESSION_MAX_WORKERS=4
```

### Runtime Configuration

```elixir
config :prismatic, :session_compression,
  enabled: true,
  schedule: "0 3 * * *",
  min_age_days: 7,
  archive_enabled: true,
  max_workers: 4,
  min_retention: 85
```

## Quality Gates

### Stage-Level Gates

Each stage has specific quality requirements that must be met before proceeding.

### Pipeline-Level Gates

- Zero critical failures across all stages
- Report generation success
- MCP broadcast success

### Automatic Rollback

If validation failure rate exceeds 10%, automatic rollback is triggered:
1. Restore original session files
2. Revert knowledge graph changes
3. Generate rollback report

## Monitoring

### Telemetry Events

```elixir
telemetry_events = [
  "[:prismatic, :pipeline, :session_compression, :started]",
  "[:prismatic, :pipeline, :session_compression, :stage_completed]",
  "[:prismatic, :pipeline, :session_compression, :compression_success]",
  "[:prismatic, :pipeline, :session_compression, :compression_failure]",
  "[:prismatic, :pipeline, :session_compression, :pattern_detected]",
  "[:prismatic, :pipeline, :session_compression, :knowledge_integrated]",
  "[:prismatic, :pipeline, :session_compression, :completed]",
  "[:prismatic, :pipeline, :session_compression, :rollback]"
]
```

### Metrics Dashboard

Monitor pipeline health via:
- Processing time trends
- Compression ratio distribution
- Retention percentage averages
- Pattern detection rates
- Knowledge contribution counts
- Validation success rates

## Integration Points

### Commands Integration

- `/session-compress` - Manual compression
- `/context-preserve` - Pre-compression coordination
- `/evolve` - Evolution cycle integration

### Agents Integration

- `session-compressor-specialist` - Primary compression
- `context-preservation-specialist` - Context management
- `pattern-quality-analyst` - Pattern validation

### Workflows Integration

- `context-preservation` - Coordination protocol
- `quality-enforcement` - Quality gate integration

## Best Practices

1. **Review Daily Reports** - Monitor compression effectiveness
2. **Adjust Age Thresholds** - Based on storage needs
3. **Monitor Retention** - Ensure quality targets met
4. **Audit Pattern Library** - Validate pattern contributions
5. **Test Restoration** - Periodically verify restoration capability

---

**Metadata**:
- **Created**: 2025-12-11
- **AIAD Version**: 1.0.0
- **Status**: Production Ready
- **Schedule**: Daily at 3 AM UTC
- **Integration**: Full AIAD pipeline specification
