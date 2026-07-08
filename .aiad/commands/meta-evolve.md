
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

**MANDATORY FIRST ACTION** (binding for `/meta-evolve`):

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


# /meta-evolve - Evolve the Evolution System

**Command**: `/meta-evolve`
**Version**: 2.0.0 (GitLab-Native + AIAD-Integrated)
**Authority**: SUPREME + SELF-RECURSIVE + GITLAB-OBSERVABLE + AIAD-INTEGRATED
**Updated**: 2025-12-26
**Classification**: META-EVOLUTION | SELF-RECURSIVE | LIVING INTELLIGENCE | OBSERVABLE
**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

The `/meta-evolve` command enables the AIAD ecosystem to evolve its own evolutionary infrastructure.
This is true meta-evolution: the system improving its ability to improve itself.

---

## Command Specification

```yaml
command-spec:
  id: "meta-evolve"
  name: "/meta-evolve"
  version: "2.0.0"
  description: "Evolve the evolution system itself - meta-recursive improvement with GitLab tracking and AIAD statistics"

  agent: "meta-evolution-orchestrator"

  # Command contributes to its own evolution
  evolution_loop:
    auto_genetic_encoding: true
    contributes_to_fitness: true
    gitlab_native: true
    aiad_statistics: true

  capabilities:
    self_evolution: true
    gitlab_tracking: true
    aiad_statistics: true
    session_learning: true
    recursive_improvement: true
    intelligence_amplification: true

  actions:
    - introspect    # Self-analyze evolution effectiveness
    - feedback      # Report improvements back to system
    - genetic       # Extract improvements as genetic material
    - breed         # Create evolution variants
    - status        # Show meta-evolution state
    - heal          # Repair evolution infrastructure
    - amplify       # Amplify successful patterns
    - converge      # Force convergence of evolution branches
    - sync          # Sync with GitLab issues
    - stats         # Generate AIAD statistics report

  parameters:
    action:
      type: string
      required: true
      enum: [introspect, feedback, genetic, breed, status, heal, amplify, converge, sync, stats]
      description: "Meta-evolution action to perform"

    scope:
      type: string
      required: false
      default: "ecosystem"
      enum: [ecosystem, agents, commands, workflows, patterns, evolution, platform]
      description: "Scope of meta-evolution"

    depth:
      type: string
      required: false
      default: "standard"
      enum: [shallow, standard, deep, recursive]
      description: "Depth of analysis/operation"

    population_size:
      type: integer
      required: false
      default: 20
      description: "Population size for breeding operations"

    generations:
      type: integer
      required: false
      default: 5
      description: "Number of generations for evolution"

    fitness_threshold:
      type: float
      required: false
      default: 0.85
      description: "Minimum fitness for breeding selection"

    gitlab_issue:
      type: integer
      required: false
      description: "GitLab issue ID for tracking"

    gitlab_tracking:
      type: boolean
      required: false
      default: true
      description: "Enable GitLab progress tracking"

    aiad_stats:
      type: boolean
      required: false
      default: true
      description: "Include AIAD statistics in output"

    dry_run:
      type: boolean
      required: false
      default: false
      description: "Preview changes without applying"

  outputs:
    - type: meta_evolution_report
      format: markdown
      path: ".aiad/meta-evolution/"
      description: "Meta-evolution analysis and results"

    - type: gitlab_comments
      format: comments
      description: "Real-time GitLab issue updates"

    - type: aiad_statistics
      format: json
      path: ".aiad/statistics.json"
      description: "Updated AIAD ecosystem statistics"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Actions

### introspect
Self-analyze the evolution system's effectiveness with GitLab tracking.

```bash
/meta-evolve introspect
/meta-evolve introspect --scope agents --depth deep
/meta-evolve introspect --scope ecosystem --depth recursive --gitlab-issue 1234
```

**Output:**
- Evolution system health score
- Component effectiveness metrics
- Improvement opportunities
- Bottleneck identification
- Emergence detection status
- GitLab comment with analysis summary

### feedback
Report improvements and learnings back to the evolution system.

```bash
/meta-evolve feedback
/meta-evolve feedback --scope commands
/meta-evolve feedback --agent-improvements --gitlab-issue 1234
```

**Output:**
- Feedback integration status
- Updated fitness scores
- Pattern propagation status
- Learning integration metrics
- GitLab issue update

### genetic
Extract successful improvements as genetic material for future evolution.

```bash
/meta-evolve genetic
/meta-evolve genetic --from-emergent-patterns
/meta-evolve genetic --scope workflows --gitlab-issue 1234
```

**Output:**
- Extracted genetic traits
- Fitness scores
- Inheritance candidates
- Mutation opportunities
- GitLab tracking of genetic changes

### breed
Create evolution system variants through genetic operations.

```bash
/meta-evolve breed
/meta-evolve breed --population-size 50 --generations 10
/meta-evolve breed --fitness-threshold 0.9 --gitlab-issue 1234
```

**Output:**
- Generated variants
- Fitness evaluations
- Selection results
- Promoted improvements
- GitLab issue with breeding results

### status
Show comprehensive meta-evolution status with AIAD statistics.

```bash
/meta-evolve status
/meta-evolve status --detailed --aiad-stats
/meta-evolve status --scope agents --gitlab-issue 1234
```

**Output:**
- Overall evolution health
- Component fitness scores
- Active evolution cycles
- Pending improvements
- Genealogy summary
- AIAD ecosystem statistics

### heal
Repair evolution infrastructure issues.

```bash
/meta-evolve heal
/meta-evolve heal --scope mycelial
/meta-evolve heal --aggressive --gitlab-issue 1234
```

**Output:**
- Issues detected
- Repairs applied
- Health restoration status
- Prevention recommendations
- GitLab issue tracking

### amplify
Amplify successful patterns across the ecosystem.

```bash
/meta-evolve amplify
/meta-evolve amplify --pattern "error-handling-v3"
/meta-evolve amplify --confidence 0.9 --gitlab-issue 1234
```

**Output:**
- Patterns amplified
- Propagation coverage
- Adoption metrics
- Impact assessment
- GitLab tracking

### converge
Force convergence of divergent evolution branches.

```bash
/meta-evolve converge
/meta-evolve converge --strategy best-fitness
/meta-evolve converge --preserve-diversity --gitlab-issue 1234
```

**Output:**
- Branches analyzed
- Convergence strategy
- Merged improvements
- Diversity metrics
- GitLab summary

### sync
Synchronize meta-evolution state with GitLab issues.

```bash
/meta-evolve sync
/meta-evolve sync --gitlab-issue 1234
/meta-evolve sync --create-issues
```

**Output:**
- Issues synchronized
- Comments created
- Time tracking updated
- Labels applied

### stats
Generate comprehensive AIAD ecosystem statistics.

```bash
/meta-evolve stats
/meta-evolve stats --detailed
/meta-evolve stats --format json --output .aiad/statistics.json
```

**Output:**
- Agent statistics (total, by generation, by category)
- Command statistics (total, by authority)
- Workflow statistics
- Quality metrics
- Evolution history

---

## GitLab Integration

### Progress Tracking Module

```elixir
defmodule MetaEvolve.GitLabTracking do
  @moduledoc """
  GitLab-native progress tracking for meta-evolution operations
  """

  def create_progress_comment(issue_id, action, phase, opts \\ []) do
    estimated_time = Keyword.get(opts, :estimated_time, "N/A")
    actual_time = Keyword.get(opts, :actual_time, "0")
    affected_areas = Keyword.get(opts, :affected_areas, [])
    findings = Keyword.get(opts, :findings, [])
    next_steps = Keyword.get(opts, :next_steps, [])

    comment_body = """
    🧬 **META-EVOLVE Progress Update**

    **Action**: #{action}
    **Phase**: #{phase}

    ⏳ **Estimated time**: #{estimated_time} min
    ⏱ **Actual time**: #{actual_time} min

    🔧 **Affected areas**:
    #{format_list(affected_areas)}

    📊 **Findings**:
    #{format_list(findings)}

    ➡️ **Next steps**:
    #{format_list(next_steps)}

    ---
    _Updated: #{DateTime.utc_now() |> DateTime.to_string()}_
    """

    GitLabAPI.create_issue_comment(issue_id, comment_body)
  end

  def create_introspection_report(issue_id, results) do
    comment = """
    🔍 **META-EVOLVE Introspection Complete**

    ## Evolution System Health

    | Component | Score | Status |
    |-----------|-------|--------|
    | Agent Evolution | #{results.agent_evolution.score}% | #{status_emoji(results.agent_evolution.status)} |
    | Command Evolution | #{results.command_evolution.score}% | #{status_emoji(results.command_evolution.status)} |
    | Pattern Propagation | #{results.pattern_propagation.score}% | #{status_emoji(results.pattern_propagation.status)} |
    | Mycelial Network | #{results.mycelial_network.score}% | #{status_emoji(results.mycelial_network.status)} |
    | Learning Integration | #{results.learning_integration.score}% | #{status_emoji(results.learning_integration.status)} |

    ## Improvement Opportunities

    #{format_opportunities(results.opportunities)}

    ## Bottlenecks Identified

    #{format_bottlenecks(results.bottlenecks)}

    ## Emergence Detection

    - **New Capabilities Detected**: #{results.emergence.new_capabilities}
    - **Pattern Emergence Rate**: #{results.emergence.rate}%
    - **Intelligence Growth**: #{results.emergence.intelligence_growth}%

    ---
    **Generated by**: META-EVOLVE v2.0.0
    **Timestamp**: #{DateTime.utc_now() |> DateTime.to_string()}
    """

    GitLabAPI.create_issue_comment(issue_id, comment)
  end

  defp status_emoji(:healthy), do: "✅"
  defp status_emoji(:degraded), do: "⚠️"
  defp status_emoji(:critical), do: "❌"
  defp status_emoji(_), do: "❓"
end
```

### Time Tracking Integration

```elixir
defmodule MetaEvolve.TimeTracking do
  @moduledoc """
  Precise time tracking for meta-evolution operations
  """

  defstruct [
    :action,
    :phase,
    :estimated_minutes,
    :start_time,
    :actual_minutes,
    :deviation_percent,
    :deviation_reasons
  ]

  def start_action(action, estimated_minutes) do
    %__MODULE__{
      action: action,
      estimated_minutes: estimated_minutes,
      start_time: DateTime.utc_now(),
      actual_minutes: 0,
      deviation_percent: 0.0,
      deviation_reasons: []
    }
  end

  def complete_action(%__MODULE__{} = tracking) do
    end_time = DateTime.utc_now()
    actual_minutes = DateTime.diff(end_time, tracking.start_time, :minute)
    deviation_percent = calculate_deviation(tracking.estimated_minutes, actual_minutes)

    %{tracking |
      actual_minutes: actual_minutes,
      deviation_percent: deviation_percent,
      deviation_reasons: analyze_deviation(deviation_percent)
    }
  end

  def update_gitlab_time(issue_id, tracking) do
    GitLabAPI.update_issue_time_tracking(
      issue_id,
      time_spent: "#{tracking.actual_minutes}m",
      remaining_time_estimate: "0m"
    )
  end
end
```

---

## AIAD Statistics Integration

### Statistics Collection

```elixir
defmodule MetaEvolve.AIADStats do
  @moduledoc """
  Comprehensive AIAD ecosystem statistics for meta-evolution
  """

  def collect_full_statistics do
    %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      agents: collect_agent_stats(),
      commands: collect_command_stats(),
      workflows: collect_workflow_stats(),
      evolution: collect_evolution_stats(),
      quality: collect_quality_stats(),
      mycelial: collect_mycelial_stats()
    }
  end

  defp collect_agent_stats do
    agents = Path.wildcard(".aiad/agents/*.agent.md")

    %{
      total: length(agents),
      by_generation: count_by_generation(agents),
      by_category: count_by_category(agents),
      by_authority: count_by_authority(agents),
      mycelial_enabled: count_mycelial_enabled(agents),
      auto_repair_enabled: count_auto_repair_enabled(agents),
      generation_5_percentage: calculate_gen5_percentage(agents)
    }
  end

  defp collect_command_stats do
    commands = Path.wildcard(".aiad/commands/*.md")

    %{
      total: length(commands),
      by_authority: count_command_authority(commands),
      gitlab_enabled: count_gitlab_enabled(commands),
      aiad_integrated: count_aiad_integrated(commands)
    }
  end

  defp collect_workflow_stats do
    workflows = Path.wildcard(".aiad/workflows/*.workflow.md")
    pipelines = Path.wildcard(".aiad/pipelines/*.pipeline.md")

    %{
      total_workflows: length(workflows),
      total_pipelines: length(pipelines),
      combined: length(workflows) + length(pipelines)
    }
  end

  defp collect_evolution_stats do
    %{
      mega_evolve_cycles: count_mega_evolve_cycles(),
      meta_evolve_cycles: count_meta_evolve_cycles(),
      agents_upgraded_total: count_total_upgrades(),
      last_evolution: get_last_evolution_time(),
      evolution_success_rate: calculate_evolution_success_rate()
    }
  end

  defp collect_mycelial_stats do
    agents = Path.wildcard(".aiad/agents/*.agent.md")
    mycelial_agents = Enum.filter(agents, &has_mycelial_intelligence?/1)

    %{
      network_size: length(mycelial_agents),
      coverage_percentage: (length(mycelial_agents) / length(agents) * 100) |> Float.round(1),
      patterns_propagated: count_propagated_patterns(),
      emergence_detected: count_emergence_events()
    }
  end

  def generate_stats_report(stats) do
    """
    # AIAD Ecosystem Statistics Report

    **Generated**: #{stats.timestamp}

    ## Agent Statistics

    | Metric | Value |
    |--------|-------|
    | Total Agents | #{stats.agents.total} |
    | Generation 5 | #{stats.agents.by_generation[5] || 0} (#{stats.agents.generation_5_percentage}%) |
    | Mycelial Enabled | #{stats.agents.mycelial_enabled} |
    | Auto-Repair Enabled | #{stats.agents.auto_repair_enabled} |

    ### By Generation
    #{format_generation_table(stats.agents.by_generation)}

    ### By Category
    #{format_category_table(stats.agents.by_category)}

    ## Command Statistics

    | Metric | Value |
    |--------|-------|
    | Total Commands | #{stats.commands.total} |
    | GitLab-Enabled | #{stats.commands.gitlab_enabled} |
    | AIAD-Integrated | #{stats.commands.aiad_integrated} |

    ## Workflow Statistics

    | Metric | Value |
    |--------|-------|
    | Workflows | #{stats.workflows.total_workflows} |
    | Pipelines | #{stats.workflows.total_pipelines} |
    | Combined | #{stats.workflows.combined} |

    ## Evolution Statistics

    | Metric | Value |
    |--------|-------|
    | MEGA-EVOLVE Cycles | #{stats.evolution.mega_evolve_cycles} |
    | META-EVOLVE Cycles | #{stats.evolution.meta_evolve_cycles} |
    | Agents Upgraded (Total) | #{stats.evolution.agents_upgraded_total} |
    | Success Rate | #{stats.evolution.evolution_success_rate}% |

    ## Mycelial Network

    | Metric | Value |
    |--------|-------|
    | Network Size | #{stats.mycelial.network_size} |
    | Coverage | #{stats.mycelial.coverage_percentage}% |
    | Patterns Propagated | #{stats.mycelial.patterns_propagated} |
    | Emergence Events | #{stats.mycelial.emergence_detected} |

    ## Quality Metrics

    | Metric | Value |
    |--------|-------|
    | Quality Score | #{stats.quality.score}/100 |
    | Violations | #{stats.quality.violations} |
    | Test Coverage | #{stats.quality.test_coverage}% |

    ---
    **Doctrine**: NO MERCY, NO DOUBTS
    **Generated by**: META-EVOLVE v2.0.0
    """
  end

  def update_statistics_file(stats) do
    path = ".aiad/statistics.json"

    json_stats = %{
      "last_updated" => stats.timestamp,
      "agents" => %{
        "total" => stats.agents.total,
        "by_generation" => stats.agents.by_generation,
        "by_category" => stats.agents.by_category,
        "mycelial_enabled" => stats.agents.mycelial_enabled,
        "auto_repair_enabled" => stats.agents.auto_repair_enabled
      },
      "commands" => %{
        "total" => stats.commands.total,
        "gitlab_enabled" => stats.commands.gitlab_enabled,
        "aiad_integrated" => stats.commands.aiad_integrated
      },
      "workflows" => stats.workflows,
      "evolution" => stats.evolution,
      "mycelial" => stats.mycelial,
      "quality" => stats.quality
    }

    File.write!(path, Jason.encode!(json_stats, pretty: true))
    {:ok, path}
  end
end
```

---

## Examples

### Full Evolution Cycle with GitLab Tracking

```bash
# 1. Analyze current state with GitLab tracking
/meta-evolve introspect --depth deep --gitlab-issue 1234

# 2. Extract genetic material from successes
/meta-evolve genetic --from-emergent-patterns --gitlab-issue 1234

# 3. Breed new variants
/meta-evolve breed --population-size 30 --generations 5 --gitlab-issue 1234

# 4. Report learnings back
/meta-evolve feedback --gitlab-issue 1234

# 5. Check final status with AIAD stats
/meta-evolve status --detailed --aiad-stats --gitlab-issue 1234
```

### Quick Health Check with Stats

```bash
/meta-evolve status --aiad-stats
```

### Emergency Healing with GitLab

```bash
/meta-evolve heal --aggressive --gitlab-issue 1234
/meta-evolve converge --strategy best-fitness --gitlab-issue 1234
```

### Pattern Amplification

```bash
# Identify high-fitness patterns
/meta-evolve introspect --scope patterns --gitlab-issue 1234

# Amplify successful ones
/meta-evolve amplify --confidence 0.85 --gitlab-issue 1234
```

### Generate AIAD Statistics

```bash
# Full statistics report
/meta-evolve stats --detailed

# Export to JSON
/meta-evolve stats --format json --output .aiad/statistics.json

# With GitLab comment
/meta-evolve stats --gitlab-issue 1234
```

---

## Integration with Other Commands

| Command | Integration |
|---------|-------------|
| `/mega-evolve` | META-EVOLVE is Phase 5 of MEGA-EVOLVE |
| `/evolve` | Meta-evolve tracks /evolve effectiveness |
| `/mendelize` | Genetic operations feed into meta-evolution |
| `/mycelialize` | Pattern propagation informs meta-learning |
| `/orchestrate` | Coordination patterns become genetic material |
| `/gitlab-sync` | Synchronize evolution state with GitLab |

---

## Fitness Metrics

```yaml
meta_evolution_fitness:
  evolution_effectiveness:
    description: "How well does evolution improve the system"
    weight: 0.3
    measurement: "quality_score_improvement / cycles"

  pattern_propagation_success:
    description: "Success rate of pattern spreading"
    weight: 0.2
    measurement: "patterns_adopted / patterns_proposed"

  emergence_detection_rate:
    description: "How often new capabilities are detected"
    weight: 0.2
    measurement: "new_capabilities / evolution_cycles"

  feedback_loop_latency:
    description: "Speed of improvement integration"
    weight: 0.15
    measurement: "time_to_integration_minutes"

  diversity_maintenance:
    description: "Genetic diversity preservation"
    weight: 0.15
    measurement: "unique_patterns / total_patterns"

  gitlab_tracking_coverage:
    description: "Percentage of operations tracked in GitLab"
    weight: 0.1
    measurement: "tracked_operations / total_operations"
```

---

## Output Files

Meta-evolution generates:

| File | Description |
|------|-------------|
| `.aiad/meta-evolution/effectiveness-scorecard.md` | Evolution effectiveness metrics |
| `.aiad/meta-evolution/fitness-landscape.json` | Fitness scores for all components |
| `.aiad/meta-evolution/genetic-lineages.md` | Genetic inheritance tracking |
| `.aiad/meta-evolution/emergence-log.md` | Detected emergent capabilities |
| `.aiad/meta-evolution/evolution-history.json` | Complete evolution history |
| `.aiad/statistics.json` | AIAD ecosystem statistics |

---

## Related

- [Meta-Evolution Config](.aiad/meta-evolution/config.yaml)
- [Self-Aware Agent Template](.aiad/agents/templates/self-aware-agent.template.md)
- [Evolution Orchestrator](.aiad/agents/meta-evolution-orchestrator.agent.md)
- [/mega-evolve Command](../../sites/promo/content/commands/mega-evolve.md)
- [/evolve Command](../../sites/promo/content/commands/evolve.md)
- [/mendelize Command](../../sites/promo/content/commands/mendelize.md)
- [/mycelialize Command](../../sites/promo/content/commands/mycelialize.md)

---

**Authority**: SUPREME + SELF-RECURSIVE | **Classification**: META-EVOLUTION
**Version**: 2.0.0 with GitLab-Native + AIAD-Integrated capabilities

*The /meta-evolve command enables the evolution system to evolve itself with full GitLab observability and AIAD ecosystem statistics tracking.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
