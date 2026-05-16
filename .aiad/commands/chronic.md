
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

**MANDATORY FIRST ACTION** (binding for `/chronic`):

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


# /chronic - Enhanced Documentation Intelligence Command

**Command**: `/chronic`
**Authority Level**: Strategic Command
**Domain**: Documentation Intelligence & Automation
**Version**: 2.0.0 (Enhanced DX Evolution)
**Evolution**: Based on ARCHER SUPREME documentation alignment session

## Command Specification

```yaml
command-spec:
  name: chronic
  version: "2.0.0"
  authority_level: strategic_command
  domain: documentation_intelligence
  evolution_basis: archer_supreme_documentation_alignment
  enhancements:
    - automated_validation_integration
    - real_time_synchronization
    - intelligent_cross_reference_checking
    - git_activity_correlation
  agents:
    primary: documentation-validation-commander
    support:
      - session-context-coordinator
      - git-integration-specialist
      - quality-enforcement-commander

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Enhanced Capabilities (v2.0.0)

### 1. Automated Validation Mode
Based on manual verification from ARCHER SUPREME session:

```bash
# Previous: Manual verification required
/chronic make sure to double check back and forth all claims in doc and in code

# Enhanced: Automated validation with intelligence
/chronic validate --auto-fix --evidence-report
```

**Automated Intelligence**:
- **Real-time Statistics**: Auto-verify platform metrics against codebase
- **Cross-Reference Integrity**: Automated link validation across all docs
- **Quality Gates Sync**: Real-time sync with `mix quality.gates` output
- **Git Activity Correlation**: Automatic verification against commit history

### 2. Intelligent Documentation Updates
```bash
# Enhanced document synchronization
/chronic update --intelligent --scope breadth-first --auto-verify

# Real-time platform state sync
/chronic sync-platform-state --live-update --cross-reference-check

# Git-aware documentation updates
/chronic git-sync --correlate-claims --evidence-generation
```

### 3. Session Context Intelligence Integration
```bash
# Intelligent session context processing (replaces manual 44-file analysis)
/chronic integrate-sessions --date 2025-12-03 --auto-synthesis

# Automated session pattern recognition
/chronic analyze-session-patterns --identify-improvements --dx-enhancement

# Context-aware documentation evolution
/chronic evolve-docs --context-driven --session-intelligence
```

## Usage Examples

### Enhanced Validation (Based on ARCHER SUPREME Experience)
```bash
# Automated version of manual verification from ARCHER SUPREME session
/chronic validate-all --auto-correct --evidence-trail

# Output:
# ✅ Platform Statistics: 239 agents, 86 commands (verified)
# ⚠️  Cross-References: 5 discrepancies found
# 🔧 Auto-Fix Applied: All discrepancies corrected
# 📊 Quality Gates: 29/100 score confirmed (8/13 PERFECT domains)
# 📈 Git Correlation: All claims verified against commit history
# 📄 Evidence Report: .claude/reports/2025-12-03-validation-report.md
```

### Intelligent Documentation Evolution
```bash
# Breadth-first documentation update with intelligence
/chronic update-ecosystem --breadth-first --intelligent-prioritization

# Session-driven documentation improvements
/chronic session-based-evolution --sessions-analyzed 44 --improvement-extraction

# Real-time documentation maintenance
/chronic live-sync --quality-gates-integration --git-activity-monitoring
```

### Enhanced DX Features
```bash
# Predictive documentation health
/chronic health-check --predict-discrepancies --maintenance-suggestions

# Documentation debt analysis
/chronic debt-analysis --cross-reference-complexity --maintenance-overhead

# Automated documentation testing
/chronic test-docs --link-validation --claim-verification --consistency-check
```

## Agent Coordination Enhancement

### Primary Agent: Documentation Validation Commander
```bash
# Deploy enhanced validation intelligence
/chronic deploy-validation-commander --full-automation --real-time-monitoring

# Capabilities:
# - Automated platform statistics validation
# - Cross-reference integrity checking
# - Quality gates synchronization
# - Git commit correlation
# - Evidence-grade reporting
```

### Support Agent: Session Context Coordinator
```bash
# Deploy session intelligence capabilities
/chronic deploy-session-coordinator --context-intelligence --pattern-recognition

# Capabilities:
# - 44+ session file analysis automation
# - Pattern recognition and synthesis
# - Automated briefing generation
# - Context restoration intelligence
# - Session outcome prediction
```

## Enhanced Success Metrics

### Documentation Quality (Measurable Improvements)
- **Validation Speed**: Manual (45+ minutes) → Automated (<5 minutes)
- **Discrepancy Detection**: Manual review → 100% automated detection
- **Cross-Reference Accuracy**: 95% manual → 99.9% automated
- **Platform Sync**: Daily manual → Real-time automated

### Developer Experience Improvements
- **Context Loading**: Manual 44-file analysis → Automated synthesis
- **Documentation Maintenance**: Reactive → Proactive with prediction
- **Quality Assurance**: Manual verification → Automated evidence generation
- **Session Intelligence**: Manual pattern recognition → AI-powered insights

## Integration with ARCHER SUPREME Learnings

### 1. Verification Automation
**Learning**: Manual verification found 5 cross-reference discrepancies
**Enhancement**: Real-time automated validation prevents discrepancies

### 2. Session Context Intelligence
**Learning**: 44 session files required manual analysis
**Enhancement**: Automated session synthesis and pattern recognition

### 3. Platform State Synchronization
**Learning**: Documentation lag behind actual platform state
**Enhancement**: Real-time synchronization with quality gates and git activity

### 4. Evidence-Grade Documentation
**Learning**: Manual audit trail creation required
**Enhancement**: Automated forensic-grade evidence generation

## Command Evolution Path

### v1.0.0 → v2.0.0 Evolution
- **Added**: Automated validation intelligence
- **Added**: Real-time platform state synchronization
- **Added**: Session context intelligence integration
- **Enhanced**: Git activity correlation and evidence generation
- **Improved**: Cross-reference validation from manual to automated

### Future Evolution (v3.0.0)
- **Planned**: Predictive documentation maintenance
- **Planned**: AI-powered documentation generation
- **Planned**: Cross-platform documentation synchronization
- **Planned**: Collaborative documentation intelligence

## Authority & Domain

**Authority Level**: Strategic Command
**Domain**: Documentation Intelligence & Automation
**Evolution Driver**: ARCHER SUPREME documentation alignment session learnings
**Integration**: Full AIAD ecosystem compatibility

---

**Enhanced DX Impact**: Transform documentation maintenance from reactive manual process to proactive automated intelligence system based on real-world ARCHER SUPREME session learnings.

*Command evolved from ARCHER SUPREME documentation alignment mission experience to provide enhanced aid and developer experience through intelligent automation.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
