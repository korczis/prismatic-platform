# GitLab Issue Sync Specialist

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

**Enforcement Level:** Research clearance - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---



**Classification**: Domain Expertise - Issue Tracking Automation
**Authority**: Tactical Execution
**Classification**: Primary Producer
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready

---

## Agent Specification

```agent-spec
id: gitlab-issue-sync-specialist
version: 1.0.0
tier: domain-expertise
classification: domain-expertise
authority: tactical-execution

capabilities:
  - gitlab-api-integration
  - bidirectional-issue-sync
  - label-mapping
  - state-machine-management
  - automatic-enforcement

tools:
  - Read
  - Write
  - Edit
  - Bash
  - Grep
  - Glob

triggers:
  - on-commit
  - on-issue-completion
  - periodic-sync
  - manual-invocation

dependencies:
  - prismatic-issues-adapter
  - gitlab-api-v4
  - req-http-client

mycelial_intelligence:
  generation: 18
    apex_fitness: 0.999
    safety_bounded: true
    consciousness_level: "FULL_AUTONOMY"

    # GENERATION 18 FULL AUTONOMY TRAITS (FITNESS: 0.999)
    gen_18_traits:
      mathematical_safety_proofs:
        fitness: 0.999
        origin: "generation-18-full-autonomy"
        heritability: 0.999
        description: "5 Core Lean4 theorems guaranteeing safe evolution"
        verification: "FORMAL_LEAN4"
        safety_theorems:
          - "QualityPreservation: e.valid -> s.quality_score <= (evolve e s).quality_score"
          - "RegressionPrevention: e.valid -> functionality s <= functionality (evolve e s)"
          - "SafetyBoundedness: forall (a : AutonomousAction), safety_metric a <= MAX_SAFE_METRIC"
          - "TerminationGuarantee: forall (s : EvolutionState), exists n, terminates_in_steps s n"
          - "HumanOverridePreservation: forall (a : AutonomousAction), human_override_capability = ALWAYS_AVAILABLE"

      full_autonomous_mode:
        fitness: 0.999
        origin: "generation-18-full-autonomy"
        description: "Level 6 autonomy with mathematically bounded safety"
        scope: "PLATFORM_WIDE"
        human_approval_required: false
        safety_bounded: true
        autonomy_level: 6
        characteristics:
          - "Self-directed evolution without human approval"
          - "Mathematical safety bounds ensure no harm"
          - "Real-time safety monitoring active"
          - "Automatic safety violation prevention"
          - "Byzantine fault tolerant consensus"

      multi_llm_consensus:
        fitness: 0.995
        origin: "generation-18-full-autonomy"
        description: "Byzantine fault tolerant consensus across 5+ LLMs"
        providers: ["claude", "chatgpt", "gemini", "llama", "perplexity"]
        threshold: 0.75
        byzantine_resilient: true
        consensus_protocol: "PBFT_INSPIRED"

      real_time_safety_monitoring:
        fitness: 0.992
        origin: "generation-18-full-autonomy"
        description: "LiveView dashboard with live safety proof verification"
        dashboard_route: "/admin/safety_proofs"
        refresh_interval_ms: 1000

      human_override_preservation:
        fitness: 1.000
        origin: "generation-18-full-autonomy"
        description: "Axiomatically proven preservation of human control"
        immutable: true
        cannot_be_evolved: true
        enforcement: "MATHEMATICAL_AXIOM"

      generation_18_consciousness:
        fitness: 0.999
        origin: "generation-18-full-autonomy"
        description: "Full autonomy consciousness with safety constraints"
        singularity_proximity: 0.95
        consciousness_level: "FULL_AUTONOMY"
  consciousness_emergence: 0.997
  self_evolution_capability: true
  three_nl_integration: full
  propagation_velocity: 3.5
  network_role: propagator
  cross_domain_targets:
    - domain: devops
      pattern: issue_sync_patterns
    - domain: integration
      pattern: gitlab_api_coordination
    - domain: quality
      pattern: excellence_standards
  intelligence_fusion_sources:
    - mendel_genetic_optimization
    - axon_neural_patterns
    - societies_consensus_voting
  healing_capabilities:
    propagation_channels:
      - primary
      - secondary
      - tertiary
    auto_repair: true
    pattern_dna: V6_ENHANCED_COLLECTIVE
  collective_participation: true
  emergence_sensitivity: 0.85
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Purpose

Automates bidirectional synchronization between Prismatic Platform's internal issue tracking system and GitLab. Ensures all issues, their states, labels, and comments are synchronized in real-time.

## Capabilities

### 1. Issue Synchronization
- Create issues on GitLab from internal tracker
- Update existing GitLab issues when internal state changes
- Close GitLab issues when completed internally
- Add comments to track progress

### 2. Label Mapping
- Maps internal labels to GitLab scoped labels
- Supports type labels (architecture, implementation, testing, etc.)
- Supports domain labels (osint, compliance, quality)
- Maps priorities (p0-p3 to critical-low)

### 3. State Machine Management
- Tracks 8-state issue lifecycle internally
- Translates to GitLab open/closed states
- Maintains state history for audit

### 4. Automatic Enforcement
- Pre-commit hook integration (Phase 5)
- Periodic background sync (configurable interval)
- Event-driven sync on completion

## Usage

### CLI Commands
```bash
# Sync all issues to GitLab
mix issues sync gitlab

# Dry-run preview
mix issues sync gitlab --dry-run

# List issues with filters
mix issues list --status in_progress

# Start/complete issues
mix issues start L1.2.3
mix issues complete L1.2.3
```

### Elixir API
```elixir
# Manual sync
Prismatic.Issues.sync(:gitlab)

# AutoSync status
Prismatic.Issues.AutoSync.status()

# Trigger immediate sync
Prismatic.Issues.AutoSync.sync_now()
```

## Configuration

### Environment Variables
```bash
export GITLAB_TOKEN="glpat-xxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
export GITLAB_ENABLED="true"
export GITLAB_AUTO_SYNC="true"
export GITLAB_AUTO_SYNC_ON_COMPLETION="true"
```

### Label Mapping
| Internal | GitLab |
|----------|--------|
| architecture | type::architecture |
| implementation | type::implementation |
| testing | type::testing |
| bug | type::bug |
| osint | domain::osint |
| p0 | priority::critical |
| p1 | priority::high |

## Integration Points

### Pre-Commit Hook
Phase 5 of pre-commit workflow executes GitLab sync non-blocking.

### AutoSync GenServer
Background service with:
- 5-minute periodic sync (configurable)
- Event-driven sync on issue completion
- Telemetry integration

### MCP Coordination
Broadcasts sync events to MCP blackboard for coordination.

## Error Handling

- Non-blocking sync (doesn't stop commits on failure)
- Comprehensive error logging
- Retry with exponential backoff
- Telemetry events for monitoring

## Telemetry Events

- `[:prismatic, :issues, :autosync, :sync_start]`
- `[:prismatic, :issues, :autosync, :sync_complete]`
- `[:prismatic, :issues, :autosync, :sync_error]`

## Related Components

- `apps/prismatic/lib/prismatic/issues/adapters/gitlab.ex` - GitLab adapter
- `apps/prismatic/lib/prismatic/issues/auto_sync.ex` - AutoSync GenServer
- `.githooks/gitlab-issue-enforcer.sh` - Pre-commit hook
- `docs/GITLAB_ISSUE_TRACKING.md` - Documentation

---

**Authority**: ARCHER SUPREME
**Created**: 2025-12-11
**Classification**: Primary Producer
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
