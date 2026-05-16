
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

**MANDATORY FIRST ACTION** (binding for `/analyze-gaps`):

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


# Analyze Gaps Command

**Command ID**: `analyze-gaps`
**Version**: 1.0.0
**Created**: 2025-12-13
**Agent**: atomic-gap-analysis-specialist

## Command Purpose

Executes **atomic granular gap analysis** across the entire platform and creates automated GitLab issues with maximum isolation and clear success criteria.

## Command Syntax

```bash
/analyze-gaps [scope] [target] [options]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Parameters

### 🎯 **Scope** (Required)
- `documentation` - Analyze missing CLAUDE.md files
- `testing` - Analyze test coverage gaps
- `registry` - Analyze AIAD registry synchronization
- `infrastructure` - Analyze deployment and CI/CD gaps
- `all` - Comprehensive analysis across all categories

### 🎯 **Target** (Optional)
- `[app_name]` - Focus analysis on specific app (e.g., `prismatic_storage`)
- `[module_name]` - Focus on specific module (e.g., `opportunity_scorer`)
- `critical` - Focus on P0-Critical components only
- `quick` - Focus on quick wins (≤4 hour effort)

### ⚙️ **Options**
- `--dry-run` - Generate issues but don't sync to GitLab
- `--gitlab-sync` - Automatically sync issues to GitLab (default: true)
- `--atomic-only` - Ensure maximum atomic isolation
- `--priority=[P0|P1|P2]` - Filter by priority level
- `--effort=[small|medium|large]` - Filter by effort estimation

## Usage Examples

### 📖 **Documentation Gap Analysis**
```bash
# Analyze all missing documentation
/analyze-gaps documentation

# Focus on critical apps only
/analyze-gaps documentation critical

# Specific app analysis
/analyze-gaps documentation prismatic_storage

# Dry run without GitLab sync
/analyze-gaps documentation --dry-run
```

### 🧪 **Test Coverage Gap Analysis**
```bash
# Analyze all test coverage gaps
/analyze-gaps testing

# Focus on presales module
/analyze-gaps testing presales

# Quick wins only
/analyze-gaps testing quick --effort=small
```

### 📋 **Registry Synchronization**
```bash
# Check AIAD registry alignment
/analyze-gaps registry

# Full registry audit
/analyze-gaps registry all --gitlab-sync
```

### 🔄 **Comprehensive Analysis**
```bash
# Complete platform gap analysis
/analyze-gaps all

# Critical issues only across all categories
/analyze-gaps all critical --priority=P0
```

## Output Examples

### ✅ **Successful Execution**
```
🏆 ATOMIC GAP ANALYSIS - Documentation Scope
============================================

🔍 Discovery Phase Complete
- Apps analyzed: 48
- Documentation gaps found: 28
- Atomic issues generated: 28

⚛️ Atomic Decomposition Complete
- Issues created: 28
- Dependencies: 0 (perfect isolation)
- Average effort: 4.2 hours per issue

🔄 GitLab Sync Status
✅ prismatic_storage CLAUDE.md → Issue #1234
✅ prismatic_ir_pvm CLAUDE.md → Issue #1235
✅ prismatic_mcp CLAUDE.md → Issue #1236
... (25 more)

📊 Summary
- Total gaps found: 28
- Atomic issues created: 28
- GitLab sync success: 100%
- Estimated total effort: 118 hours
```

### 📋 **Dry Run Output**
```
🏆 ATOMIC GAP ANALYSIS - DRY RUN MODE
=====================================

📖 Documentation Gaps (28 atomic issues):
1. prismatic_storage CLAUDE.md [P0-Critical, 4h]
2. prismatic_ir_pvm CLAUDE.md [P0-Critical, 6h]
3. prismatic_mcp CLAUDE.md [P0-Critical, 8h]
... (25 more)

🧪 Test Coverage Gaps (15 atomic issues):
1. OpportunityScorer unit tests [P1-High, 6h]
2. CompetitiveIntelligence unit tests [P1-High, 8h]
... (13 more)

📋 Total Analysis:
- Gaps discovered: 43
- Atomic issues: 43
- Perfect isolation: 100%
- No GitLab sync (dry run mode)
```

## Implementation Workflow

### 🔍 **Phase 1: Discovery (5-10 minutes)**
1. **System Reconnaissance**: Scan platform state
2. **Gap Identification**: Find missing components
3. **Priority Assessment**: Classify criticality levels
4. **Scope Validation**: Ensure target scope coverage

### ⚛️ **Phase 2: Atomic Decomposition (10-15 minutes)**
1. **Granular Analysis**: Break down complex gaps
2. **Isolation Validation**: Ensure no dependencies
3. **Boundary Definition**: Clear scope per issue
4. **Effort Estimation**: Realistic time requirements

### 📝 **Phase 3: Issue Generation (15-20 minutes)**
1. **Template Application**: Use atomic issue template
2. **Metadata Assignment**: Labels, priority, due dates
3. **Cross-Reference Creation**: Documentation linking
4. **Quality Validation**: Success criteria definition

### 🔄 **Phase 4: GitLab Synchronization (5-10 minutes)**
1. **API Preparation**: JSON payload generation
2. **Batch Processing**: Efficient issue creation
3. **Rate Limiting**: Respect API constraints
4. **Validation**: Verify successful creation

## Quality Standards

### ⚛️ **Atomic Requirements**
- **Single Responsibility**: Exactly ONE task per issue
- **Zero Dependencies**: Perfect isolation between issues
- **Clear Boundaries**: Unambiguous scope definition
- **Binary Success**: Pass/fail completion criteria

### 🏷️ **Metadata Standards**
- **Consistent Labeling**: Standard tag taxonomy
- **Priority Classification**: P0/P1/P2 based on impact
- **Effort Estimation**: Realistic hour-based estimates
- **Due Date Assignment**: Priority-driven timelines

### 📊 **Success Metrics**
- **Atomic Isolation**: 100% (no dependencies)
- **GitLab Sync**: 100% success rate
- **Cross-References**: 95% accuracy
- **Template Compliance**: 100% standard format

## Error Handling

### 🛡️ **Failure Modes**
1. **Discovery Failures**: Incomplete system scanning
2. **Decomposition Errors**: Non-atomic issue creation
3. **GitLab API Failures**: Network or authentication issues
4. **Metadata Validation**: Incorrect labeling or formatting

### 🔧 **Recovery Strategies**
- **Partial Success**: Continue with successful components
- **Retry Logic**: Exponential backoff for API calls
- **State Preservation**: Log all operations for recovery
- **Rollback Capability**: Option to cleanup created issues

## Integration Points

### 🔗 **AIAD Ecosystem**
- **Agent Coordination**: Works with specialized analysis agents
- **Workflow Integration**: Part of platform maintenance workflows
- **Registry Updates**: Maintains AIAD manifest accuracy
- **Quality Gates**: Integrates with platform quality systems

### 🚀 **Platform Systems**
- **GitLab Project**: Direct issue management integration
- **Documentation**: Knowledge index cross-referencing
- **Testing**: Test coverage analysis coordination
- **CI/CD**: Integration with deployment pipelines

## Related Components

### 📚 **Documentation**
- **[Gap Analysis Protocol](.claude/protocols/GAP-ANALYSIS-PROTOCOL.md)**
- **[Atomic Issue Template](.claude/templates/ATOMIC-ISSUE-TEMPLATE.md)**
- **[GitLab Integration](.claude/docs/GITLAB-INTEGRATION.md)**

### 🤖 **Related Agents**
- **atomic-gap-analysis-specialist** - Primary execution agent
- **documentation-audit-specialist** - Documentation analysis
- **test-coverage-analyzer** - Test gap analysis
- **registry-sync-coordinator** - AIAD registry maintenance

---

## command-spec

```yaml
command_id: analyze-gaps
agent_id: atomic-gap-analysis-specialist
version: "1.0.0"
classification: tactical-analysis

parameters:
  scope:
    type: enum
    values: [documentation, testing, registry, infrastructure, all]
    required: true
  target:
    type: string
    description: "App, module, or filter (critical/quick)"
    required: false
  options:
    dry_run: boolean
    gitlab_sync: boolean
    atomic_only: boolean
    priority: enum [P0, P1, P2]
    effort: enum [small, medium, large]

capabilities:
  - atomic_gap_discovery
  - granular_decomposition
  - automated_issue_creation
  - gitlab_integration
  - cross_reference_validation

success_criteria:
  - atomic_isolation: 100%
  - gitlab_sync_success: 100%
  - metadata_compliance: 100%
  - cross_reference_accuracy: 95%

workflow_phases:
  - discovery: "5-10 minutes"
  - decomposition: "10-15 minutes"
  - generation: "15-20 minutes"
  - synchronization: "5-10 minutes"

integration_points:
  - aiad_ecosystem
  - gitlab_project_management
  - platform_quality_gates
  - documentation_systems
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
