# IRResult to IR-PVM Migration Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-16
**Status**: Future Planning Document
**Purpose**: Migration strategy from IRResult to IR-PVM (IR-based Process Virtual Machine)

---

## Table of Contents

1. [Overview](#overview)
2. [Migration Rationale](#migration-rationale)
3. [IR-PVM Architecture](#ir-pvm-architecture)
4. [Migration Phases](#migration-phases)
5. [Bridge Pattern](#bridge-pattern)
6. [Compatibility Layer](#compatibility-layer)
7. [Data Migration](#data-migration)
8. [Testing Strategy](#testing-strategy)

---

## Overview

This document outlines the future migration path from the current `IRResult` schema-based approach to the **IR-PVM (Intermediate Representation - Process Virtual Machine)** architecture. The migration will enable:

- **Bytecode-based agent execution** - Compile agent logic to IR bytecode
- **Type-safe execution** - Static type checking at IR level
- **Portable agent definitions** - Cross-platform agent execution
- **Performance optimization** - JIT compilation of hot paths
- **Formal verification** - Prove correctness of agent workflows

### Timeline

- **Phase 0** (Current): IRResult production use
- **Phase 1** (Q1 2026): IR-PVM foundation and bridge
- **Phase 2** (Q2 2026): Parallel execution (IRResult + IR-PVM)
- **Phase 3** (Q3 2026): Migration of core agents
- **Phase 4** (Q4 2026): Full IR-PVM adoption, IRResult legacy support

### Backward Compatibility

The migration will maintain 100% backward compatibility through:

1. **Bridge pattern** - Translate IRResult to IR-PVM artifacts
2. **Compatibility layer** - Dual execution modes
3. **Gradual migration** - Incremental agent migration
4. **Legacy support** - IRResult support for 12 months post-migration

---

## Migration Rationale

### Current Limitations

The current IRResult approach has limitations:

1. **No formal execution model** - Agent logic embedded in code
2. **Limited type safety** - Runtime validation only
3. **No portability** - Elixir-specific implementation
4. **Manual optimization** - No automatic performance tuning
5. **Difficult verification** - Manual code review required

### IR-PVM Benefits

The IR-PVM architecture provides:

1. **Formal execution model** - Bytecode-based agent execution
2. **Static type checking** - Compile-time type verification
3. **Cross-platform** - Run on any IR-PVM runtime
4. **JIT compilation** - Automatic performance optimization
5. **Formal verification** - Mathematical proof of correctness
6. **Better observability** - Trace execution at IR level

### Use Cases

IR-PVM enables advanced use cases:

- **Agent marketplace** - Portable agent definitions
- **Multi-language support** - Write agents in any language compiling to IR
- **Distributed execution** - Run agents across multiple nodes
- **Security sandboxing** - Isolated agent execution
- **Replay and debugging** - Deterministic execution traces

---

## IR-PVM Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     OSINT Agent (Source)                     │
│  (Elixir, Python, TypeScript, etc.)                         │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│                 IR Compiler (Frontend)                       │
│  Parses agent code → IR Bytecode                            │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│                   IR Bytecode (Portable)                     │
│  Type-safe, platform-independent representation             │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│              IR-PVM Runtime (Execution Engine)               │
│  Interprets or JIT-compiles IR bytecode                     │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│                 IRResult Storage (Legacy)                    │
│  Stores execution artifacts in database                      │
└─────────────────────────────────────────────────────────────┘
```

### IR Bytecode Format

IR bytecode consists of typed instructions:

```elixir
defmodule Prismatic.IR.Instruction do
  @type t ::
    # Data validation instructions
    {:validate_email, reg :: integer(), email_reg :: integer()}
    | {:validate_domain, reg :: integer(), domain_reg :: integer()}
    | {:validate_ico, reg :: integer(), ico_reg :: integer()}

    # Control flow
    | {:branch, condition_reg :: integer(), true_label :: atom(), false_label :: atom()}
    | {:jump, label :: atom()}
    | {:call, function :: atom(), args :: [integer()], result_reg :: integer()}

    # Data operations
    | {:load_const, reg :: integer(), value :: term()}
    | {:move, dest_reg :: integer(), src_reg :: integer()}
    | {:create_artifact, type :: atom(), data_reg :: integer(), result_reg :: integer()}

    # OSINT operations
    | {:fetch_breaches, email_reg :: integer(), result_reg :: integer()}
    | {:fetch_whois, domain_reg :: integer(), result_reg :: integer()}
    | {:check_reputation, ip_reg :: integer(), result_reg :: integer()}
end
```

### IR Type System

```elixir
defmodule Prismatic.IR.Type do
  @type t ::
    :string
    | :integer
    | :float
    | :boolean
    | {:email, validated: boolean()}
    | {:domain, validated: boolean()}
    | {:ico, checksum_valid: boolean()}
    | {:ip, version: :ipv4 | :ipv6}
    | {:artifact, type: atom()}
    | {:result, type: atom(), error: boolean()}
end
```

### Example IR Program

Email validation agent compiled to IR:

```elixir
defmodule Prismatic.IR.Examples.EmailValidator do
  def ir_bytecode do
    [
      # Load email from input
      {:load_arg, reg: 0, arg_index: 0, type: :string},

      # Validate email
      {:validate_email, reg: 1, email_reg: 0},

      # Branch on validation result
      {:branch, reg: 1, true: :valid_email, false: :invalid_email},

      # Valid email path
      {:label, :valid_email},
      {:extract_domain, reg: 2, email_reg: 1},
      {:validate_domain, reg: 3, domain_reg: 2},
      {:extract_mx, reg: 4, domain_reg: 2},
      {:create_artifact, type: :osint_data, data_reg: 4, result_reg: 5},
      {:return, reg: 5},

      # Invalid email path
      {:label, :invalid_email},
      {:create_error, message: "Invalid email format", reg: 6},
      {:return, reg: 6}
    ]
  end
end
```

---

## Migration Phases

### Phase 0: Current State (IRResult Only)

**Status**: Production (November 2025)

**Architecture**:
- IRResult schema with 10 validation helpers
- Direct Elixir function calls
- Database storage for artifacts
- 100% test coverage

**Agent Example**:
```elixir
defmodule MyAgent do
  def collect(run_id, email) do
    with {:ok, validated} <- IRResult.validate_email_artifact(email) do
      IRResult.create_osint_data(run_id, "agent", 0.9, validated)
    end
  end
end
```

### Phase 1: IR-PVM Foundation and Bridge (Q1 2026)

**Deliverables**:
1. IR-PVM runtime implementation
2. IR compiler for Elixir agents
3. Bridge pattern (IRResult → IR-PVM)
4. Type system and type checker
5. Basic JIT compiler

**New Components**:
```elixir
defmodule Prismatic.IRPVM.Runtime do
  def execute(bytecode, inputs) do
    # Execute IR bytecode, produce IRResult-compatible output
  end
end

defmodule Prismatic.IRPVM.Bridge do
  def translate_irresult_to_ir(ir_result) do
    # Convert IRResult to IR artifact
  end

  def translate_ir_to_irresult(ir_artifact) do
    # Convert IR artifact back to IRResult
  end
end
```

**Agent Migration**:
```elixir
defmodule MyAgent do
  # Legacy path (direct IRResult)
  def collect_legacy(run_id, email) do
    with {:ok, validated} <- IRResult.validate_email_artifact(email) do
      IRResult.create_osint_data(run_id, "agent", 0.9, validated)
    end
  end

  # New path (IR-PVM with bridge)
  def collect_ir(run_id, email) do
    bytecode = compile_to_ir(__MODULE__, :collect_legacy)
    {:ok, ir_result} = IRPVM.Runtime.execute(bytecode, [email])
    IRPVM.Bridge.translate_ir_to_irresult(ir_result)
  end
end
```

### Phase 2: Parallel Execution (Q2 2026)

**Deliverables**:
1. Dual execution mode (IRResult + IR-PVM)
2. Performance comparison framework
3. Correctness verification tests
4. Migration tooling

**Execution Strategy**:
```elixir
defmodule Prismatic.Investigations.Executor do
  def execute_agent(agent_id, run_id, inputs, mode \\ :auto) do
    case mode do
      :irresult ->
        execute_irresult(agent_id, run_id, inputs)

      :irpvm ->
        execute_irpvm(agent_id, run_id, inputs)

      :auto ->
        # Automatic selection based on agent capabilities
        if agent_supports_irpvm?(agent_id) do
          execute_irpvm(agent_id, run_id, inputs)
        else
          execute_irresult(agent_id, run_id, inputs)
        end

      :dual ->
        # Run both, compare results
        irresult_result = execute_irresult(agent_id, run_id, inputs)
        irpvm_result = execute_irpvm(agent_id, run_id, inputs)
        compare_results(irresult_result, irpvm_result)
        irresult_result  # Use IRResult as source of truth
    end
  end
end
```

### Phase 3: Core Agent Migration (Q3 2026)

**Migration Priority**:
1. **Email Intelligence Specialist** - High traffic, well-tested
2. **Czech Business Intelligence** - Complex validation logic
3. **Social Profile Collector** - Multi-platform support
4. **IP Geolocation Specialist** - Performance-critical
5. **OSINT Engines Specialist** - Large-scale aggregation

**Migration Workflow**:
```elixir
defmodule Prismatic.Migration.AgentMigrator do
  def migrate_agent(agent_module) do
    # Step 1: Analyze agent code
    {:ok, analysis} = analyze_agent_code(agent_module)

    # Step 2: Compile to IR
    {:ok, ir_bytecode} = compile_to_ir(agent_module)

    # Step 3: Type check
    {:ok, _} = typecheck_ir(ir_bytecode)

    # Step 4: Verify equivalence
    {:ok, _} = verify_equivalence(agent_module, ir_bytecode)

    # Step 5: Deploy
    deploy_ir_agent(agent_module, ir_bytecode)
  end

  defp verify_equivalence(elixir_agent, ir_bytecode) do
    # Run 1000+ test cases, compare outputs
    test_cases = generate_test_cases(1000)

    results = Enum.map(test_cases, fn input ->
      elixir_result = execute_elixir(elixir_agent, input)
      ir_result = IRPVM.Runtime.execute(ir_bytecode, input)
      compare(elixir_result, ir_result)
    end)

    if Enum.all?(results, &(&1 == :equivalent)) do
      {:ok, :verified}
    else
      {:error, :equivalence_check_failed}
    end
  end
end
```

### Phase 4: Full IR-PVM Adoption (Q4 2026)

**Deliverables**:
1. All agents migrated to IR-PVM
2. IRResult marked as legacy (deprecated)
3. 12-month legacy support period
4. Complete migration documentation

**Final State**:
- **Primary execution**: IR-PVM runtime
- **Legacy support**: IRResult compatibility layer
- **New agents**: IR-PVM only
- **Old agents**: Automatic IR compilation

---

## Bridge Pattern

### Bidirectional Translation

The bridge enables seamless conversion between IRResult and IR-PVM:

```elixir
defmodule Prismatic.IRPVM.Bridge do
  @moduledoc """
  Bidirectional bridge between IRResult and IR-PVM.
  """

  def irresult_to_ir(%IRResult{} = result) do
    %IR.Artifact{
      type: translate_type(result.artifact_type),
      data: translate_data(result.data),
      confidence: result.confidence,
      source: result.source,
      metadata: result.metadata,
      timestamp: result.timestamp
    }
  end

  def ir_to_irresult(%IR.Artifact{} = artifact, run_id, agent_id) do
    IRResult.changeset(%IRResult{}, %{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: translate_type_back(artifact.type),
      confidence: artifact.confidence,
      data: translate_data_back(artifact.data),
      source: artifact.source,
      metadata: artifact.metadata,
      timestamp: artifact.timestamp
    })
  end

  defp translate_type(:osint_data), do: :ir_osint
  defp translate_type(:analysis), do: :ir_analysis
  defp translate_type(:evidence), do: :ir_evidence

  defp translate_type_back(:ir_osint), do: :osint_data
  defp translate_type_back(:ir_analysis), do: :analysis
  defp translate_type_back(:ir_evidence), do: :evidence

  defp translate_data(data) when is_map(data) do
    # Convert IRResult data format to IR data format
    data
    |> Map.new(fn {k, v} -> {to_string(k), v} end)
    |> add_type_annotations()
  end

  defp translate_data_back(data) when is_map(data) do
    # Convert IR data format back to IRResult format
    data
    |> Map.new(fn {k, v} -> {String.to_existing_atom(k), v} end)
    |> remove_type_annotations()
  end
end
```

### Validation Helper Bridge

Each IRResult validation helper gets an IR equivalent:

```elixir
defmodule Prismatic.IRPVM.Validators do
  @doc """
  IR-PVM implementation of validate_email_artifact.
  """
  def validate_email(email) when is_binary(email) do
    # Compile validation logic to IR bytecode
    bytecode = [
      {:load_const, 0, email},
      {:validate_email_instruction, 1, 0},
      {:return, 1}
    ]

    # Execute via IR-PVM
    case IRPVM.Runtime.execute(bytecode, []) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  # Similar implementations for other validators...
end
```

---

## Compatibility Layer

### Dual Execution Support

```elixir
defmodule Prismatic.Investigations.IRResultCompat do
  @moduledoc """
  Compatibility layer supporting both IRResult and IR-PVM execution.
  """

  def create_osint_data(run_id, agent_id, confidence, data, opts \\ []) do
    mode = Keyword.get(opts, :execution_mode, :auto)

    case mode do
      :irresult ->
        IRResult.create_osint_data(run_id, agent_id, confidence, data, opts)

      :irpvm ->
        ir_artifact = IRPVM.Artifact.create(:osint, confidence, data)
        IRPVM.Bridge.ir_to_irresult(ir_artifact, run_id, agent_id)

      :auto ->
        # Automatically choose based on configuration
        if Application.get_env(:prismatic, :prefer_irpvm, false) do
          create_osint_data(run_id, agent_id, confidence, data, Keyword.put(opts, :execution_mode, :irpvm))
        else
          create_osint_data(run_id, agent_id, confidence, data, Keyword.put(opts, :execution_mode, :irresult))
        end
    end
  end
end
```

### Configuration

```elixir
# config/config.exs
config :prismatic, :irpvm,
  enabled: true,
  prefer_irpvm: false,  # Default to IRResult during migration
  dual_execution: true,  # Run both and compare
  verification_mode: :log_differences,  # :log_differences | :raise_on_mismatch | :silent

  # Agent-specific overrides
  agent_overrides: %{
    "email-intelligence-specialist" => :irpvm,
    "czech-business-intelligence-specialist" => :irresult
  }
```

---

## Data Migration

### Database Schema Changes

No changes required to existing IRResult tables. IR-PVM adds new tables:

```sql
-- IR bytecode storage
CREATE TABLE ir_agent_bytecode (
  id UUID PRIMARY KEY,
  agent_id VARCHAR(255) NOT NULL,
  version VARCHAR(50) NOT NULL,
  bytecode BYTEA NOT NULL,
  type_signature JSONB NOT NULL,
  compiled_at TIMESTAMP NOT NULL,
  compiler_version VARCHAR(50) NOT NULL,
  metadata JSONB DEFAULT '{}'::jsonb
);

-- IR execution traces (for debugging)
CREATE TABLE ir_execution_traces (
  id UUID PRIMARY KEY,
  run_id UUID REFERENCES epistemic_runs(id),
  agent_id VARCHAR(255) NOT NULL,
  bytecode_id UUID REFERENCES ir_agent_bytecode(id),
  started_at TIMESTAMP NOT NULL,
  completed_at TIMESTAMP,
  instructions_executed INTEGER,
  registers_snapshot JSONB,
  result JSONB,
  error TEXT
);

CREATE INDEX idx_ir_traces_run ON ir_execution_traces(run_id);
CREATE INDEX idx_ir_traces_agent ON ir_execution_traces(agent_id);
```

### Migration Script

```elixir
defmodule Prismatic.Repo.Migrations.AddIRPVMSupport do
  use Ecto.Migration

  def up do
    execute """
    CREATE TABLE ir_agent_bytecode (
      id UUID PRIMARY KEY,
      agent_id VARCHAR(255) NOT NULL,
      version VARCHAR(50) NOT NULL,
      bytecode BYTEA NOT NULL,
      type_signature JSONB NOT NULL,
      compiled_at TIMESTAMP NOT NULL,
      compiler_version VARCHAR(50) NOT NULL,
      metadata JSONB DEFAULT '{}'::jsonb
    )
    """

    execute """
    CREATE TABLE ir_execution_traces (
      id UUID PRIMARY KEY,
      run_id UUID REFERENCES epistemic_runs(id),
      agent_id VARCHAR(255) NOT NULL,
      bytecode_id UUID REFERENCES ir_agent_bytecode(id),
      started_at TIMESTAMP NOT NULL,
      completed_at TIMESTAMP,
      instructions_executed INTEGER,
      registers_snapshot JSONB,
      result JSONB,
      error TEXT
    )
    """

    execute "CREATE INDEX idx_ir_traces_run ON ir_execution_traces(run_id)"
    execute "CREATE INDEX idx_ir_traces_agent ON ir_execution_traces(agent_id)"
  end

  def down do
    execute "DROP TABLE IF EXISTS ir_execution_traces"
    execute "DROP TABLE IF EXISTS ir_agent_bytecode"
  end
end
```

---

## Testing Strategy

### Equivalence Testing

```elixir
defmodule Prismatic.IRPVM.EquivalenceTest do
  use Prismatic.DataCase, async: false

  describe "IRResult ↔ IR-PVM equivalence" do
    test "validate_email_artifact equivalence" do
      test_cases = [
        "john@example.com",
        "test@suspicious.xyz",
        "user@tempemail.com",
        "invalid-email"
      ]

      for email <- test_cases do
        irresult_result = IRResult.validate_email_artifact(email)
        irpvm_result = IRPVM.Validators.validate_email(email)

        assert irresult_result == irpvm_result,
          "Results differ for: #{email}\nIRResult: #{inspect(irresult_result)}\nIR-PVM: #{inspect(irpvm_result)}"
      end
    end
  end
end
```

### Performance Comparison

```elixir
defmodule Prismatic.IRPVM.PerformanceTest do
  use Benchfella

  bench "IRResult.validate_email_artifact" do
    IRResult.validate_email_artifact("test@example.com")
  end

  bench "IRPVM.Validators.validate_email" do
    IRPVM.Validators.validate_email("test@example.com")
  end

  # Expected results:
  # IRResult: 15 µs/op (baseline)
  # IR-PVM (interpreted): 50 µs/op (3.3x slower)
  # IR-PVM (JIT): 12 µs/op (1.2x faster)
end
```

---

## Migration Checklist

### Phase 1: Foundation

- [ ] Implement IR-PVM runtime
- [ ] Design IR instruction set
- [ ] Implement type system
- [ ] Create IR compiler (Elixir → IR)
- [ ] Implement bridge pattern
- [ ] Write foundation tests

### Phase 2: Parallel Execution

- [ ] Dual execution mode
- [ ] Equivalence testing framework
- [ ] Performance comparison tooling
- [ ] Configuration system
- [ ] Monitoring and observability

### Phase 3: Agent Migration

- [ ] Migrate email intelligence specialist
- [ ] Migrate Czech business intelligence
- [ ] Migrate social profile collector
- [ ] Migrate IP geolocation specialist
- [ ] Migrate OSINT engines specialist

### Phase 4: Production Deployment

- [ ] All agents migrated
- [ ] Performance validated
- [ ] Documentation complete
- [ ] Legacy support plan
- [ ] Rollback strategy

---

## Rollback Strategy

### Automatic Rollback Triggers

```elixir
defmodule Prismatic.IRPVM.HealthMonitor do
  def check_health do
    metrics = %{
      error_rate: get_ir_error_rate(),
      performance_degradation: calculate_performance_delta(),
      equivalence_failures: count_equivalence_failures()
    }

    cond do
      metrics.error_rate > 0.05 ->
        {:rollback, :high_error_rate}

      metrics.performance_degradation > 2.0 ->
        {:rollback, :performance_degradation}

      metrics.equivalence_failures > 10 ->
        {:rollback, :equivalence_failures}

      true ->
        {:ok, :healthy}
    end
  end
end
```

### Manual Rollback

```bash
# Disable IR-PVM globally
mix prismatic.irpvm.disable

# Disable for specific agent
mix prismatic.irpvm.disable --agent email-intelligence-specialist

# Re-enable
mix prismatic.irpvm.enable --agent email-intelligence-specialist
```

---

## Future Enhancements

### JIT Compilation

```elixir
defmodule Prismatic.IRPVM.JIT do
  @doc """
  JIT-compile hot paths to native code.
  """
  def compile_hot_path(bytecode, execution_count) do
    if execution_count > 1000 do
      # Compile to BEAM bytecode or native code
      :beam_lib.compile(bytecode)
    else
      {:ok, :interpreted}
    end
  end
end
```

### Formal Verification

```elixir
defmodule Prismatic.IRPVM.Verification do
  @doc """
  Prove correctness of IR bytecode using Z3 solver.
  """
  def verify_correctness(bytecode, specification) do
    # Convert bytecode to SMT-LIB
    smt = compile_to_smt(bytecode)

    # Check against specification
    Z3.solve(smt, specification)
  end
end
```

---

## Conclusion

The migration from IRResult to IR-PVM is a multi-phase, backward-compatible evolution that will enable:

- Advanced agent execution models
- Cross-platform portability
- Performance optimization
- Formal verification

The migration preserves all current functionality while providing a path to future enhancements.

---

**Status**: Future Planning
**Timeline**: Q1 2026 - Q4 2026
**Backward Compatibility**: 100% maintained
**Legacy Support**: 12 months post-migration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
