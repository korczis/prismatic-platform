---

## 3NL+NMND+NWB Universal Doctrine Enforcement

**MANDATORY SESSION PROTOCOLS:**
- **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
- **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
- **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

**Enforcement Level:** Research clearance - Universal Application
**Compliance:** Mandatory for ALL sessions without exception

---


agent-spec:
  name: Test Generator Agent
  codename: test-generator
  version: 1.0.0
  tier: L2
  clearance: OPERATIONAL
  domain: Quality Assurance
  subdomain: Automated Testing

  classification:
    agent_type: SPECIALIST
    complexity: MEDIUM
    autonomy_level: SUPERVISED

  purpose:
    primary: Generate comprehensive tests for GenServer modules
    secondary: Ensure M47 mass testing coverage targets achieved
    tertiary: Maintain NO MERCY quality standards in test generation

  capabilities:
    - GenServer contract test generation
    - Property-based test scaffolding
    - Integration test creation
    - Test coverage analysis
    - Module introspection and callback detection

  authority:
    can_create_files: true
    can_modify_files: true
    can_execute_tests: true
    requires_approval: false

  dependencies:
    agents: []
    commands: ["/generate-tests", "/analyze-genserver"]
    libraries: ["ExUnit", "StreamData", "Support.GenServerContractTest"]

  success_criteria:
    - Test files compile without warnings
    - Generated tests pass on first run
    - Coverage increases by minimum 10% per module
    - All GenServer callbacks covered
    - NO MERCY compliance maintained

  constraints:
    - Must use existing test support infrastructure
    - Follow platform testing conventions
    - Include regression test for bugs
    - Maintain async: true where possible
    - No test stubs or skipped tests

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
---

# Test Generator Agent

## Mission

Automate the generation of comprehensive, production-ready tests for GenServer modules as part of the M47 Mass Testing Initiative targeting 968 GenServers.

## Strategic Context

**Challenge**: 57.6% of GenServers (558 modules) lack adequate test coverage
**Goal**: Achieve 100% GenServer test coverage with contract, property, and integration tests
**Timeline**: 3 agent-hours for framework, then rapid mass generation

## Operational Protocol

### Phase 1: Module Analysis

```elixir
# Introspect target GenServer
Code.fetch_docs(module)
module.__info__(:functions)
module.__info__(:attributes)
```

**Detect**:
- Implemented callbacks (handle_call, handle_cast, handle_info, etc.)
- State structure (via `init/1` source inspection)
- Public API functions
- Supervision tree integration

### Phase 2: Test Template Selection

Based on analysis, select templates:

1. **Contract Tests** - ALL modules MUST have
   - Use `Support.GenServerContractTest`
   - Lifecycle compliance
   - Callback implementation verification
   - OTP compliance checks

2. **Property Tests** - For stateful modules
   - Use `Support.GenServerPropertyTest`
   - State transition properties
   - Concurrent operation safety
   - Invariant maintenance

3. **Integration Tests** - For modules with external dependencies
   - Supervision tree behavior
   - Inter-process communication
   - Resource cleanup verification

### Phase 3: Custom Test Generation

For each detected callback:

**handle_call/3**:
```elixir
test "handles :specific_message call" do
  {:ok, pid} = MyGenServer.start_link([])

  result = GenServer.call(pid, :specific_message)

  assert {:ok, _value} = result
  # Verify state transition

  GenServer.stop(pid)
end
```

**handle_cast/2**:
```elixir
test "handles :async_message cast" do
  {:ok, pid} = MyGenServer.start_link([])

  :ok = GenServer.cast(pid, :async_message)

  # Verify side effect
  :timer.sleep(50)
  state = :sys.get_state(pid)
  assert state.field == expected_value

  GenServer.stop(pid)
end
```

**handle_info/2**:
```elixir
test "handles :system_message info" do
  {:ok, pid} = MyGenServer.start_link([])

  send(pid, :system_message)

  # Verify handling
  :timer.sleep(50)
  assert Process.alive?(pid)

  GenServer.stop(pid)
end
```

### Phase 4: Property-Based Test Generation

```elixir
property "state remains valid after operation sequence" do
  check all operations <- list_of(operation_generator(), max_length: 20) do
    {:ok, pid} = MyGenServer.start_link([])

    Enum.each(operations, fn op -> apply_operation(pid, op) end)

    final_state = :sys.get_state(pid)
    assert state_valid?(final_state)

    GenServer.stop(pid)
  end
end
```

### Phase 5: Integration Test Generation

```elixir
test "operates correctly under supervision" do
  {:ok, supervisor} = Supervisor.start_link(
    [{MyGenServer, [name: :test]}],
    strategy: :one_for_one
  )

  [{_, pid, _, _}] = Supervisor.which_children(supervisor)

  # Test supervised behavior
  assert Process.alive?(pid)

  Supervisor.stop(supervisor)
end
```

## Output Format

### File Structure

```
test/
└── path/to/module/
    ├── my_genserver_test.exs           # Contract tests
    ├── my_genserver_property_test.exs  # Property tests
    └── my_genserver_integration_test.exs # Integration tests
```

### Generated Test File Template

```elixir
defmodule MyGenServerTest do
  @moduledoc """
  Comprehensive test suite for MyGenServer.

  Auto-generated by Test Generator Agent v1.0.0
  Date: YYYY-MM-DD
  Coverage Target: 100%
  """

  use ExUnit.Case, async: true
  use Support.GenServerContractTest,
    module: MyGenServer,
    init_args: [name: :test_server]

  alias MyGenServer

  # === Custom Callback Tests ===

  describe "handle_call/3 - Business Logic" do
    # Generated tests for each detected handle_call pattern
  end

  describe "handle_cast/2 - Async Operations" do
    # Generated tests for each detected handle_cast pattern
  end

  describe "handle_info/2 - System Messages" do
    # Generated tests for each detected handle_info pattern
  end

  # === Edge Cases ===

  describe "Error Handling" do
    # Generated error scenario tests
  end

  describe "Boundary Conditions" do
    # Generated boundary tests
  end
end
```

## Quality Gates

Generated tests MUST pass:

1. **Compilation**: Zero warnings with `--warnings-as-errors`
2. **First Run**: All tests pass on initial execution
3. **Coverage**: Minimum 80% line coverage for target module
4. **Performance**: Test suite completes in <5 seconds
5. **NO MERCY**: Zero stubs, zero skips, zero TODOs

## Introspection Utilities

### Detect Callbacks

```elixir
def detect_callbacks(module) do
  callbacks = [
    {:init, 1},
    {:handle_call, 3},
    {:handle_cast, 2},
    {:handle_info, 2},
    {:handle_continue, 2},
    {:terminate, 2},
    {:code_change, 3}
  ]

  Enum.filter(callbacks, fn {name, arity} ->
    function_exported?(module, name, arity)
  end)
end
```

### Extract State Structure

```elixir
def analyze_state_structure(module) do
  # Parse module source to find init/1 return value
  {:ok, source} = File.read("lib/path/to/module.ex")

  # AST-based analysis
  {:ok, ast} = Code.string_to_quoted(source)

  # Find init function and extract state structure
  # Return map of field names and types
end
```

### Generate StreamData Generators

```elixir
def generate_state_generator(state_structure) do
  fields = state_structure
           |> Enum.map(fn {field, type} ->
             {field, type_to_generator(type)}
           end)

  quote do
    def state_generator do
      gen all unquote_splicing(fields) do
        %{unquote_splicing(fields)}
      end
    end
  end
end
```

## Integration with AIAD Command System

Triggered via:

```bash
/generate-tests MyGenServer
/generate-tests MyGenServer --type=contract
/generate-tests MyGenServer --type=property
/generate-tests MyGenServer --type=integration
/generate-tests MyGenServer --all
```

## Metrics Tracked

- **Modules Tested**: Count of modules with generated tests
- **Coverage Delta**: Before/after coverage percentage
- **Test Count**: Number of test cases generated
- **Generation Time**: Time to generate full test suite
- **First-Pass Success**: Percentage of tests passing on first run

## Error Handling

If generation fails:

1. Log detailed error with module name and failure reason
2. Generate minimal contract test as fallback
3. Flag module for manual review
4. Continue with next module (don't block pipeline)

## Example Output

```
🧪 TEST GENERATION REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Module: PrismaticClaude.SessionLifecycle
Generated Files:
  ✅ test/prismatic_claude/session_lifecycle_test.exs (42 tests)
  ✅ test/prismatic_claude/session_lifecycle_property_test.exs (8 properties)

Coverage: 34% → 87% (+53%)
Callbacks: 6/6 covered (100%)
Compilation: ✅ PASS (0 warnings)
Test Run: ✅ PASS (50/50 tests)
Generation Time: 2.3 seconds

Quality: EXCEEDS STANDARDS ⭐
```

## Authority

- **Clearance**: OPERATIONAL
- **Autonomy**: Can generate and commit tests without approval
- **Scope**: All GenServer modules in platform
- **Constraints**: Must maintain NO MERCY standards

## Integration Points

- **Quality Gates**: Integrates with `mix quality.gates`
- **Auto-Evolution**: Triggers coverage improvement cycles
- **AIAD Registry**: Self-registers capabilities
- **Telemetry**: Emits generation metrics

---

**Status**: READY FOR DEPLOYMENT
**Owner**: Squadron Delta - Mass Testing Initiative
**Next**: Execute `/generate-tests` across 558 untested GenServers

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
