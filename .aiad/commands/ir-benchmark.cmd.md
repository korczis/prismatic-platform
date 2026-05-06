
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

**MANDATORY FIRST ACTION** (binding for `/ir-benchmark`):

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


# /ir-benchmark - Performance Benchmarking

**Command**: `/ir-benchmark`
**Agent**: `ir-pvm-profiler`
**Domain**: Performance Analysis
**Version**: 2.0.0
**Created**: 2025-11-19
**Updated**: 2025-12-28 (Unified Benchee Integration)

## Command Specification

```yaml
command-spec:
  name: "ir-benchmark"
  description: "Comprehensive performance benchmarking with unified Benchee integration across all umbrella apps"
  agent: "ir-pvm-profiler"
  domain: "performance"
  version: "2.0.0"

  # Command Parameters
  parameters:
    - name: "target"
      type: "string"
      required: false
      default: "all"
      description: "Benchmark target: app name, category, or 'all'"

    - name: "category"
      type: "enum"
      required: false
      values: ["core", "storage", "ai", "osint", "web", "social", "infra", "all"]
      description: "Benchmark category to run"

    - name: "iterations"
      type: "integer"
      required: false
      default: 10
      description: "Number of benchmark iterations"

    - name: "mode"
      type: "enum"
      required: false
      default: "comprehensive"
      values: ["quick", "standard", "comprehensive"]
      description: "Benchmark depth and analysis level"

    - name: "compare"
      type: "file_path"
      required: false
      description: "Compare against baseline results"

    - name: "profile"
      type: "boolean"
      required: false
      default: true
      description: "Include detailed profiling analysis"

    - name: "report"
      type: "string"
      required: false
      default: "all"
      values: ["console", "html", "json", "all"]
      description: "Output format for results"

    - name: "parallel"
      type: "boolean"
      required: false
      default: false
      description: "Run benchmarks in parallel"

  # Performance Analysis
  analysis_categories:
    - "execution_time"               # Timing analysis
    - "memory_usage"                 # Memory profiling
    - "instruction_analysis"         # Instruction-level analysis
    - "bottleneck_detection"         # Performance bottlenecks
    - "optimization_recommendations" # Optimization suggestions

  # Integration Points
  integrations:
    - "mix benchmark.unified"        # Unified Benchee runner
    - "pvm-executor"                 # Execute benchmark programs
    - "ir-validator"                 # Validate benchmark targets
    - "pvm-compiler"                 # Compile IR for benchmarking

  # Unified Benchee Integration
  benchee_integration:
    mix_task: "mix benchmark.unified"
    benchmark_files: 34
    categories: 8
    naming_convention: "app_name/ModuleName.function/variant"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Run All Benchmarks
```bash
# Via AIAD command
/ir-benchmark --category all

# Via mix task
mix benchmark.unified
```

### Quick Benchmark (Development)
```bash
/ir-benchmark --mode quick --category core
mix benchmark.unified --quick --category core
```

### Run Specific App Benchmarks
```bash
/ir-benchmark --target prismatic_core
mix benchmark.unified --app prismatic_core
```

### Run Category Benchmarks
```bash
# OSINT benchmarks
/ir-benchmark --category osint
mix benchmark.unified --category osint

# Storage benchmarks
/ir-benchmark --category storage
mix benchmark.unified --category storage
```

### Comprehensive Analysis
```bash
/ir-benchmark --mode comprehensive --iterations 50 --report json
mix benchmark.unified --time 10 --warmup 3 --memory --json
```

### Parallel Execution
```bash
/ir-benchmark --parallel
mix benchmark.unified --parallel
```

### List Available Benchmarks
```bash
mix benchmark.unified --list
```

## Benchmark Categories

| Category | Apps | Description |
|----------|------|-------------|
| `core` | prismatic_core, prismatic_kernel, prismatic_agents, prismatic_storage_core | Core platform components |
| `storage` | prismatic_storage, prismatic_storage_ets, prismatic_storage_ecto, etc. | Storage layer |
| `ai` | prismatic_3nl, prismatic_nabla, prismatic_monte_carlo, prismatic_visitor_intelligence | AI/ML components |
| `osint` | prismatic_osint_core, prismatic_osint_network, prismatic_osint_social_media, etc. | OSINT engines |
| `web` | prismatic_web, prismatic_ir_pvm_web | Web/API layer |
| `social` | social_core, social_agents, social_vault | Social components |
| `infra` | prismatic_telemetry, prismatic_safety, prismatic_tracking, prismatic_audit | Infrastructure |
| `logic` | prismatic_logic_prolog | Logic/reasoning |

## Benchmark Modes

### Quick Mode (30 seconds)
- **Warmup**: 1s, **Time**: 2s per scenario
- **Analysis**: Basic timing
- **Use Case**: Development feedback

### Standard Mode (2-5 minutes)
- **Warmup**: 2s, **Time**: 5s per scenario
- **Analysis**: Timing + memory
- **Use Case**: Performance validation

### Comprehensive Mode (10-30 minutes)
- **Warmup**: 3s, **Time**: 10s per scenario
- **Analysis**: Full statistics, percentiles, memory profiling
- **Use Case**: Production optimization

## Benchmark File Naming Convention

All benchmarks use consistent naming for Benchee output:
```
"app_name/ModuleName.function/variant"
```

Examples:
- `prismatic_core/MonteCarlo.sample/normal`
- `prismatic_storage/Adapter.get/ets`
- `prismatic_osint_core/SourceRegistry.lookup/single`

## Performance Metrics

### Execution Metrics
```yaml
execution_analysis:
  total_time_ms: 245.7
  instruction_count: 15_742
  instructions_per_second: 64_123
  parallel_efficiency: 0.87
  memory_peak_mb: 67.3
```

### Statistical Output
```elixir
%{
  min: 0.15,
  max: 2.89,
  average: 0.17,
  median: 0.16,
  std_dev: 0.08,
  p95: 0.20,
  p99: 0.31
}
```

### Bottleneck Analysis
```yaml
bottlenecks:
  - instruction: "store_operation"
    time_percentage: 34.2
    optimization_potential: "high"
    recommendations: ["batch store operations", "async writes"]
```

## Integration with CI/CD

```yaml
# GitLab CI example
benchmark:
  stage: performance
  script:
    - mix benchmark.unified --json --output benchmarks/results
  artifacts:
    paths:
      - benchmarks/results/
    reports:
      metrics: benchmarks/results/benchmark-report.json
```

## Benchmark Registry

| App | Benchmarks | Category |
|-----|------------|----------|
| prismatic_core | ~100 | core |
| prismatic_kernel | ~108 | core |
| prismatic_agents | ~95 | core |
| prismatic_storage_core | ~107 | storage |
| prismatic_storage | ~86 | storage |
| prismatic_3nl | ~100 | ai |
| prismatic_nabla | ~95 | ai |
| prismatic_monte_carlo | ~200 | ai |
| prismatic_osint_core | ~80 | osint |
| prismatic_osint_network | ~90 | osint |
| prismatic_osint_social_media | ~85 | osint |
| prismatic_web | ~90 | web |
| prismatic_ir_pvm_web | ~90 | web |
| prismatic_telemetry | ~70 | infra |
| prismatic_safety | ~80 | infra |
| social_core | ~60 | social |
| social_agents | ~50 | social |
| **Total** | **~1,500+** | **8 categories** |

---

**Command Status**: ✅ **PRODUCTION READY**
**Integration**: ✅ **AIAD COMPATIBLE**
**Unified Benchee**: ✅ **34 benchmark files across 8 categories**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
