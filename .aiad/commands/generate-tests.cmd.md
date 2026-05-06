---
command-spec:
  name: Generate Tests
  command: /generate-tests
  version: 1.0.0
  tier: OPERATIONAL
  category: Quality Assurance
  authority: AUTONOMOUS

  purpose:
    primary: Auto-generate comprehensive tests for GenServer modules
    secondary: Accelerate M47 mass testing coverage initiative
    tertiary: Ensure NO MERCY quality standards in testing

  usage:
    base: "/generate-tests <module_name> [options]"
    examples:
      - "/generate-tests PrismaticClaude.SessionLifecycle"
      - "/generate-tests PrismaticClaude.SessionLifecycle --type=contract"
      - "/generate-tests PrismaticClaude.SessionLifecycle --type=property"
      - "/generate-tests PrismaticClaude.SessionLifecycle --all"
      - "/generate-tests --batch apps/prismatic_claude/**/*.ex"
      - "/generate-tests --untested-only"

  parameters:
    required:
      - name: module_name
        type: string
        description: Fully qualified module name (or --batch flag)

    optional:
      - name: type
        type: enum
        values: [contract, property, integration, all]
        default: all
        description: Type of tests to generate

      - name: batch
        type: string
        description: Glob pattern for batch generation

      - name: untested-only
        type: boolean
        default: false
        description: Only generate for modules without tests

      - name: dry-run
        type: boolean
        default: false
        description: Show what would be generated without creating files

      - name: force
        type: boolean
        default: false
        description: Overwrite existing test files

  output:
    format: structured_report
    includes:
      - generated_files: list of created test files
      - coverage_delta: before/after coverage percentages
      - test_count: number of test cases created
      - compilation_status: success/failure
      - first_run_status: test pass/fail counts

  success_criteria:
    - All generated files compile without warnings
    - Generated tests pass on first run
    - Coverage increases by minimum 10%
    - NO MERCY compliance maintained

  error_handling:
    - Module not found: ERROR + exit
    - Module not a GenServer: ERROR + exit
    - File already exists (without --force): ERROR + exit
    - Generation failure: WARNING + fallback to minimal contract test

  integration:
    agents: [test-generator]
    mix_tasks: [quality.gates, test]
    telemetry: ["[:aiad, :command, :generate_tests, :*]"]

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
---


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

**MANDATORY FIRST ACTION** (binding for `/generate-tests`):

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


# /generate-tests Command

## Purpose

Automate comprehensive test generation for GenServer modules, accelerating the M47 mass testing initiative targeting 968 GenServers.

## Strategic Context

**Challenge**: 558 untested GenServers (57.6% of total)
**Solution**: Automated test generation framework
**Impact**: Reduce manual test writing from ~3 hours/module to ~3 minutes/module (60x speedup)

## Command Flow

### 1. Input Validation

```elixir
# Validate module exists
unless Code.ensure_loaded?(module) do
  {:error, "Module #{module} not found"}
end

# Validate module is GenServer
behaviours = module.__info__(:attributes)[:behaviour] || []
unless GenServer in behaviours do
  {:error, "Module #{module} is not a GenServer"}
end
```

### 2. Module Introspection

```elixir
# Detect implemented callbacks
callbacks = [
  {:init, 1},
  {:handle_call, 3},
  {:handle_cast, 2},
  {:handle_info, 2},
  {:handle_continue, 2},
  {:terminate, 2},
  {:code_change, 3}
] |> Enum.filter(fn {name, arity} ->
  function_exported?(module, name, arity)
end)

# Analyze state structure
{:ok, state_info} = analyze_module_state(module)

# Extract public API
public_api = module.__info__(:functions)
             |> Enum.filter(fn {name, _arity} ->
               !String.starts_with?(Atom.to_string(name), "_")
             end)
```

### 3. Test Generation

**Contract Tests** (ALWAYS generated):

```elixir
test_content = """
defmodule #{module}Test do
  use ExUnit.Case, async: true
  use Support.GenServerContractTest,
    module: #{module},
    init_args: #{inspect(init_args)}

  # Custom callback tests generated here
end
"""
```

**Property Tests** (If stateful):

```elixir
property_content = """
defmodule #{module}PropertyTest do
  use ExUnit.Case
  use ExUnitProperties
  use Support.GenServerPropertyTest,
    module: #{module},
    state_generator: &#{module}.TestSupport.state_generator/0

  # Custom property tests generated here
end
"""
```

**Integration Tests** (If supervised):

```elixir
integration_content = """
defmodule #{module}IntegrationTest do
  use ExUnit.Case

  describe "Supervision Tree Integration" do
    # Generated integration tests here
  end
end
"""
```

### 4. File Creation

```elixir
# Determine file paths
module_path = module_to_path(module)
test_dir = Path.join(["test", module_path])

# Create test files
File.mkdir_p!(test_dir)

contract_file = Path.join(test_dir, "#{module_name}_test.exs")
File.write!(contract_file, contract_content)

property_file = Path.join(test_dir, "#{module_name}_property_test.exs")
File.write!(property_file, property_content)
```

### 5. Validation

```elixir
# Compile generated tests
System.cmd("mix", ["compile", "--warnings-as-errors", "--force"])

# Run generated tests
{output, exit_code} = System.cmd("mix", ["test", contract_file])

# Measure coverage delta
{:ok, before} = get_module_coverage(module)
{:ok, after} = get_module_coverage(module)
delta = after - before
```

### 6. Reporting

```elixir
"""
🧪 TEST GENERATION REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Module: #{module}
Generated Files:
  ✅ #{contract_file} (#{contract_test_count} tests)
  ✅ #{property_file} (#{property_count} properties)

Coverage: #{before}% → #{after}% (+#{delta}%)
Callbacks: #{covered_callbacks}/#{total_callbacks} covered
Compilation: #{compilation_status}
Test Run: #{test_status}
Generation Time: #{generation_time}s

Quality: #{quality_assessment}
"""
```

## Usage Examples

### Single Module

```bash
# Generate all test types
/generate-tests PrismaticClaude.SessionLifecycle

# Contract tests only
/generate-tests PrismaticClaude.SessionLifecycle --type=contract

# Dry run (preview)
/generate-tests PrismaticClaude.SessionLifecycle --dry-run
```

### Batch Generation

```bash
# All untested GenServers
/generate-tests --untested-only

# Specific app
/generate-tests --batch apps/prismatic_claude/**/*.ex

# Entire platform
/generate-tests --batch "apps/**/*.ex" --untested-only
```

### Force Overwrite

```bash
# Regenerate existing tests
/generate-tests PrismaticClaude.SessionLifecycle --force
```

## Quality Gates Integration

Generated tests MUST pass:

1. **Compilation Gate**
   ```bash
   mix compile --warnings-as-errors --force
   ```

2. **Test Execution Gate**
   ```bash
   mix test test/path/to/generated_test.exs
   ```

3. **Coverage Gate**
   ```bash
   mix test --cover
   # Verify coverage increased by ≥10%
   ```

4. **NO MERCY Gate**
   ```bash
   mix quality.gates --strict
   ```

## Batch Processing Strategy

For mass generation (558 modules):

1. **Prioritize by Domain**:
   - Critical path GenServers first (SessionLifecycle, StackConversation)
   - High-traffic modules next
   - Infrastructure GenServers
   - Utility GenServers last

2. **Parallel Generation**:
   ```elixir
   modules
   |> Task.async_stream(&generate_tests_for_module/1, max_concurrency: 8)
   |> Enum.to_list()
   ```

3. **Incremental Commits**:
   ```bash
   # Commit every 10 modules
   git add test/
   git commit -m "test: Add auto-generated tests for 10 GenServers (batch N/56)"
   ```

## Error Recovery

**Scenario**: Generation fails mid-batch

**Recovery**:
```elixir
# Resume from last successful module
{:ok, progress} = File.read(".test_generation_progress")
last_completed = Jason.decode!(progress)["last_module"]

# Continue from checkpoint
remaining_modules
|> Enum.drop_while(&(&1 != last_completed))
|> Enum.each(&generate_tests_for_module/1)
```

## Performance Metrics

Expected performance for batch generation:

| Metric | Target | Measurement |
|--------|--------|-------------|
| Generation Speed | 3 min/module | Time per module |
| Compilation Success | 100% | Zero warnings |
| First-Pass Test Success | ≥95% | Passing tests |
| Coverage Improvement | ≥10%/module | Delta coverage |
| Batch Throughput | 20 modules/hour | Total time |

For 558 modules: **~28 hours total** with parallelization

## Integration with M47 Workflow

```bash
# Phase 1: Framework deployment (COMPLETE)
- Support.GenServerContractTest ✅
- Support.GenServerPropertyTest ✅
- Test Generator Agent ✅
- /generate-tests command ✅

# Phase 2: Batch generation (IN PROGRESS)
/generate-tests --batch "apps/**/*.ex" --untested-only

# Phase 3: Validation
mix test --cover
mix quality.gates --strict

# Phase 4: Manual refinement (as needed)
# Review flagged modules
# Add domain-specific test cases
# Enhance property tests with custom generators

# Phase 5: Deployment
git commit -m "test: Complete M47 mass testing initiative - 558 GenServers"
```

## Advanced Features

### Custom Test Templates

```elixir
# User can provide custom test template
/generate-tests MyModule --template=custom_genserver_test.exs.eex
```

### AI-Enhanced Generation

```elixir
# Use LLM to generate domain-specific tests
/generate-tests MyModule --ai-enhance --llm=claude-opus-4
```

### Regression Test Generation

```elixir
# Generate regression tests from git history
/generate-tests MyModule --regression-from-git
```

## Monitoring & Telemetry

Emits telemetry events:

```elixir
:telemetry.execute(
  [:aiad, :command, :generate_tests, :start],
  %{module: module, type: type}
)

:telemetry.execute(
  [:aiad, :command, :generate_tests, :complete],
  %{
    module: module,
    files_generated: 3,
    tests_created: 42,
    coverage_delta: 53,
    duration_ms: 2300
  }
)
```

## Success Criteria

✅ Command executes without errors
✅ All generated files compile (zero warnings)
✅ Generated tests pass on first run (≥95%)
✅ Coverage increases by ≥10% per module
✅ NO MERCY compliance maintained
✅ Generation time <5 minutes per module

## Authority

- **Clearance**: OPERATIONAL
- **Autonomy**: Can generate and commit tests
- **Approval**: Not required for standard generation
- **Escalation**: Manual review if first-pass success <80%

## Next Steps

1. Execute batch generation for apps/prismatic_claude
2. Validate against quality gates
3. Measure M47 progress (0/558 → N/558)
4. Iterate and refine templates based on feedback
5. Scale to entire platform (968 GenServers)

---

**Status**: READY FOR EXECUTION
**Owner**: Test Generator Agent
**Timeline**: 28 hours for full platform coverage
**Impact**: 60x speedup in test creation velocity

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
