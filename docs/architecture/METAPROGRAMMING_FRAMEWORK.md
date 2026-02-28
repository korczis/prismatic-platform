# Prismatic Platform Metaprogramming Framework

**Version**: 1.0.0
**Last Updated**: 2026-01-26
**Status**: Complete Documentation

---

## Table of Contents

1. [Overview](#overview)
2. [Framework Architecture](#framework-architecture)
3. [Macro Systems Catalog](#macro-systems-catalog)
4. [Pluggable Component System](#pluggable-component-system)
5. [DSL Systems](#dsl-systems)
6. [Behaviour-Based Extensibility](#behaviour-based-extensibility)
7. [Testing Macros](#testing-macros)
8. [Integration Patterns](#integration-patterns)
9. [Performance Considerations](#performance-considerations)
10. [Extension Guide](#extension-guide)
11. [API Reference](#api-reference)

---

## Overview

The Prismatic Platform implements a comprehensive metaprogramming framework that enables:

- **Declarative Component Definition** - Define pipelines, traits, and behaviors declaratively
- **Compile-Time Validation** - Catch errors before runtime through macro expansion
- **Automatic Code Generation** - Generate boilerplate while preserving type safety
- **Protocol-Based Extensibility** - Extend the platform without modifying core code
- **Runtime Adaptation** - Dynamic component loading and configuration

### Key Statistics

| Metric | Count |
|--------|-------|
| `__using__` Macros | 60+ |
| Behaviour Definitions | 25+ |
| DSL Systems | 5 |
| Testing Macro Systems | 4 |
| Protocol Implementations | 15+ |

---

## Framework Architecture

```
+================================================================================+
|                    PRISMATIC METAPROGRAMMING FRAMEWORK                         |
|================================================================================|
|                                                                                 |
|  +------------------+    +-------------------+    +------------------------+    |
|  | MACRO LAYER      |    | BEHAVIOUR LAYER   |    | PROTOCOL LAYER         |    |
|  | - defmacro       |    | - @callback       |    | - defprotocol          |    |
|  | - __using__      |    | - @behaviour      |    | - defimpl              |    |
|  | - @before_compile|    | - defoverridable  |    | - Any/Struct dispatch  |    |
|  +------------------+    +-------------------+    +------------------------+    |
|           |                       |                        |                    |
|           v                       v                        v                    |
|  +------------------+    +-------------------+    +------------------------+    |
|  | DSL SYSTEMS      |    | TESTING SYSTEMS   |    | RUNTIME SYSTEMS        |    |
|  | - Pipeline DSL   |    | - Contract Tests  |    | - Dynamic Loading      |    |
|  | - Evolution DSL  |    | - Property Tests  |    | - Hot Code Swap        |    |
|  | - Prompt DSL     |    | - CRDT Tests      |    | - Registration         |    |
|  +------------------+    +-------------------+    +------------------------+    |
|                                                                                 |
+================================================================================+
```

### Design Principles

1. **Declarative Over Imperative** - Users declare intent, macros generate implementation
2. **Compile-Time Safety** - Validate as much as possible at compile time
3. **Minimal Runtime Overhead** - Generated code should be as efficient as hand-written
4. **Progressive Disclosure** - Simple cases are simple, complex cases are possible
5. **Composability** - Components can be combined and nested

---

## Macro Systems Catalog

### 1. Storage Adapter Macro

**Module**: `PrismaticStorageCore.Adapter`

**Purpose**: Define storage adapters with trait verification and automatic implementations.

```elixir
defmodule MyStorageAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [Storable, Queryable, Streamable],
    verify_at_compile_time: true

  defstruct [:config, :state]

  # Required implementations based on traits
  def get(adapter, key), do: # ...
  def put(adapter, key, value), do: # ...
  def delete(adapter, key), do: # ...
end
```

**Generated Code**:
- `@behaviour` declarations for each trait
- Default batch implementations (`get_batch/2`, `put_batch/2`, `delete_batch/2`)
- Trait introspection (`__adapter_traits__/0`, `__adapter_config__/0`)
- `@after_compile` verification hook

**Compile-Time Verification**:
```elixir
# Automatically verifies at compile time:
# - All required callbacks are implemented
# - Type signatures match trait specifications
# - No missing function clauses
```

### 2. Trait Behaviour Macro

**Module**: `PrismaticTraits.TraitBehaviour`

**Purpose**: Define personality traits with state, modifiers, and prompt generation.

```elixir
defmodule PrismaticTraits.Cognitive.Analytical do
  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical,
    base_strength: 80,
    description: "Analytical thinking and systematic problem solving",
    compatible_traits: [PrismaticTraits.Cognitive.Logical],
    opposing_traits: [PrismaticTraits.Emotional.Impulsive],
    influence_aspects: [:decision_making, :problem_solving],
    context_modifiers: %{
      topic: %{technical: 1.3, emotional: 0.7}
    },
    state: [
      logical_thinking: 0.8,
      detail_focus: 0.7,
      systematic_approach: 0.9
    ]

  # Optional override
  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    %__MODULE__{state | systematic_approach: min(1.0, state.systematic_approach + 0.1)}
  end
end
```

**Generated Code**:
- `defstruct` from `:state` option
- 15+ callback implementations with `defoverridable`
- Module attributes with `persist: true` for introspection
- `__trait_info__/0` for runtime metadata

### 3. Agent Behaviour Macro

**Module**: `PrismaticCore.Behaviour.Agent`

**Purpose**: Define agent interfaces with standard task handling.

```elixir
defmodule MyAgent do
  use GenServer
  use PrismaticCore.Behaviour.Agent

  @impl true
  def start_link(opts), do: GenServer.start_link(__MODULE__, opts)

  @impl true
  def handle_task(agent, task) do
    # Task processing
    {:ok, %{result: "processed"}}
  end

  @impl true
  def get_capabilities(agent), do: {:ok, ["data_analysis", "report_generation"]}

  @impl true
  def health_check(agent), do: :ok

  @impl true
  def get_status(agent), do: {:ok, :idle}
end
```

**Generated Code**:
- Default implementations for optional callbacks (`coordinate/3`, `delegate/3`)
- `@behaviour` declaration
- `defoverridable` for customization

### 4. Distribution Behaviour Macro

**Module**: `PrismaticMonteCarlo.Core.Behaviours.Distribution`

**Purpose**: Define probability distributions with comprehensive statistical interface.

```elixir
defmodule PrismaticMonteCarlo.Distributions.Exponential do
  use PrismaticMonteCarlo.Core.Behaviours.Distribution

  defstruct [:lambda]

  @impl true
  def new(params), do: %__MODULE__{lambda: Keyword.fetch!(params, :lambda)}

  @impl true
  def validate(%__MODULE__{lambda: lambda}) when lambda > 0, do: :ok
  def validate(_), do: {:error, :lambda_must_be_positive}

  @impl true
  def sample(%__MODULE__{lambda: lambda}) do
    -:math.log(:rand.uniform()) / lambda
  end

  @impl true
  def pdf(%__MODULE__{lambda: lambda}, x) when x >= 0 do
    lambda * :math.exp(-lambda * x)
  end
  def pdf(_, _), do: 0.0

  # ... additional implementations
end
```

**Generated Code**:
- Default `log_pdf/2` via `:math.log(pdf(...))`
- Default `sample_n/2` via list comprehension
- Default `sample_with_seed/2` via `:rand.seed/2`
- Default `sample_stream/1` via `Stream.repeatedly/1`

### 5. NABLA Level Behaviour Macro

**Module**: `PrismaticNabla.Levels.LevelBehaviour`

**Purpose**: Define cognitive processing levels in the NABLA framework.

```elixir
defmodule PrismaticNabla.Levels.BeliefFormation do
  use PrismaticNabla.Levels.LevelBehaviour

  @impl true
  def level, do: 1

  @impl true
  def name, do: "Belief Formation"

  @impl true
  def description, do: "Convert signals to structured beliefs"

  @impl true
  def process(input, context) do
    # Level-specific processing
    {:ok, %{beliefs: [...]}}
  end

  @impl true
  def validate_input(input) when is_map(input), do: :ok
  def validate_input(_), do: {:error, :invalid_input}
end
```

**Generated Code**:
- Default `init_level/1` returning `{:ok, %{}}`
- Default `transform_epistemic_state/2` identity function
- `@behaviour` declaration

---

## Pluggable Component System

### Protocol-Based Architecture

The platform uses Elixir protocols for polymorphic dispatch:

```elixir
# Core protocols in PrismaticMonteCarlo
defprotocol Sampleable do
  @spec sample(t()) :: number()
  def sample(distribution)

  @spec sample_n(t(), pos_integer()) :: [number()]
  def sample_n(distribution, n)
end

defprotocol Statistical do
  @spec mean(t()) :: float()
  def mean(distribution)

  @spec variance(t()) :: float()
  def variance(distribution)
end

defprotocol Transformable do
  @spec shift(t(), number()) :: t()
  def shift(distribution, amount)

  @spec scale(t(), number()) :: t()
  def scale(distribution, factor)
end
```

### Component Registration System

```elixir
# Registry-based component discovery
defmodule PrismaticMonteCarlo.Core.Meta.Registry do
  @moduledoc "Self-describing, introspectable distribution registry."

  # List all distributions
  def list_all, do: [:uniform, :normal, :exponential, ...]

  # Get distribution metadata
  def get(:normal) do
    %{
      module: PrismaticMonteCarlo.Distributions.Normal,
      type: :continuous,
      params: [:mean, :std],
      support: {:neg_infinity, :infinity},
      constraints: [mean: :any, std: {:gt, 0}]
    }
  end

  # Filter by type
  def continuous, do: # All continuous distributions
  def discrete, do: # All discrete distributions

  # Runtime registration
  def register(:my_custom, MyCustomDistribution, opts) do
    # Register custom distribution
  end
end
```

### Dynamic Component Loading

```elixir
# Load components at runtime
defmodule PrismaticMycelialNx.Meta.PipelineDSL.Runtime do
  @spec start(map(), keyword()) :: Supervisor.on_start()
  def start(pipeline_def, opts \\ []) do
    name = pipeline_def.name
    children = build_children(pipeline_def, opts)
    Supervisor.start_link(children, strategy: :rest_for_one, name: :"#{name}_supervisor")
  end

  defp build_children(pipeline_def, opts) do
    stages = pipeline_def.stages
    connections = build_connection_map(pipeline_def.connections)

    # Build in topological order
    {producers, rest} = Enum.split_with(stages, &(&1.type == :producer))
    {processors, consumers_and_routers} = Enum.split_with(rest, &(&1.type == :processor))

    ordered_stages = producers ++ processors ++ consumers_and_routers

    Enum.map(ordered_stages, fn stage ->
      build_child_spec(stage, connections, opts)
    end)
  end
end
```

---

## DSL Systems

### 1. Pipeline DSL

**Module**: `PrismaticMycelialNx.Meta.PipelineDSL`

**Purpose**: Declarative pipeline definition with automatic wiring.

```elixir
defmodule MyPipeline do
  use PrismaticMycelialNx.Meta.PipelineDSL

  pipeline :osint_processor do
    producer :events, source: :dag, dag: OsintGraph

    processor :validator, level: :l1
    processor :enricher, level: :l2, cache: :enrichment_cache
    processor :scorer, level: :l3

    router :domain_router do
      route :osint, to: :osint_batcher
      route :nabla, to: :nabla_batcher
      route :default, to: :default_batcher
    end

    consumer :osint_batcher, handler: &OsintHandler.handle/1
    consumer :nabla_batcher, handler: &NablaHandler.handle/1
    consumer :default_batcher, handler: &DefaultHandler.handle/1
  end
end

# Usage
{:ok, pid} = MyPipeline.start_pipeline(:osint_processor)
MyPipeline.list_pipelines()  # => [:osint_processor]
```

**Macro Expansion**:
1. `@before_compile` callback registered
2. Stage definitions accumulated via `Module.put_attribute`
3. Connection graph built from stage order
4. `start_pipeline/1`, `stop_pipeline/1`, `get_pipeline/1` generated
5. Pipeline definitions stored for runtime access

### 2. Evolution DSL

**Module**: `PrismaticMycelialNx.Evolution.DSL`

**Purpose**: Declarative evolution pipeline with dependency tracking.

```elixir
defmodule MyEvolutionPipeline do
  use PrismaticMycelialNx.Evolution.DSL

  evolution :optimize_performance do
    step :analyze, &analyze_bottlenecks/1
    step :transform, &apply_optimizations/1, depends_on: [:analyze]
    step :validate, &validate_changes/1, depends_on: [:transform]
  end

  evolution :refactor_patterns do
    step :detect, &detect_patterns/1
    step :suggest, &generate_suggestions/1, depends_on: [:detect]
    step :apply, &apply_refactoring/1, depends_on: [:suggest], condition: &should_apply?/1
  end

  parallel :multi_strategy do
    evolution :optimize_performance
    evolution :refactor_patterns
  end
end

# Execution
{:ok, result} = MyEvolutionPipeline.execute(:optimize_performance, %{code: "..."})
{:ok, results} = MyEvolutionPipeline.execute_parallel(:multi_strategy, %{})
```

**Runtime Features**:
- Automatic dependency graph construction
- Topological sort for execution order
- Conditional execution via `:condition` option
- Timeout and retry configuration
- Parallel execution via `Task.async_stream`

### 3. Prompt DSL

**Module**: `Prismatic.Prompts.DSL`

**Purpose**: Type-safe prompt definition with validation.

```elixir
defmodule MyApp.Prompts do
  use Prismatic.Prompts.DSL

  defprompt :code_review,
    title: "Code Review Assistant",
    description: "AI-powered code review",
    tags: ["development", "review"],
    version: "1.0.0",
    params: [
      code: [type: :string, required: true, description: "Code to review"],
      language: [type: :string, required: true],
      focus: [type: :enum, enum_values: ["security", "performance", "style"]]
    ],
    constraints: [
      max_code_length: 10_000
    ] do
    """
    Review the following {{language}} code:

    ```{{language}}
    {{code}}
    ```

    Focus on: {{focus}}
    """
  end
end

# Usage
{:ok, prompt} = MyApp.Prompts.get_prompt(:code_review)
{:ok, rendered} = Prismatic.Prompts.DSL.render(prompt, %{
  "code" => "def hello...",
  "language" => "elixir",
  "focus" => "security"
})
```

**Compile-Time Features**:
- Parameter type validation
- Required parameter checking
- Template syntax validation
- Deterministic prompt ID generation

### 4. Broadway Pipeline DSL

**Module**: `PrismaticMycelialNx.Broadway.Pipeline`

**Purpose**: High-throughput event processing with Broadway.

```elixir
defmodule MyBroadwayPipeline do
  use PrismaticMycelialNx.Broadway.Pipeline,
    name: :my_pipeline,
    producers: [
      dag: [dag: OsintGraph, concurrency: 2],
      external: [fetch_fn: &MyAPI.fetch/1, concurrency: 1]
    ],
    processors: [
      default: [concurrency: 8, max_demand: 100]
    ],
    batchers: [
      osint: [batch_size: 50, batch_timeout: 1000],
      nabla: [batch_size: 100, batch_timeout: 2000]
    ],
    dlq: [enabled: true, store: :dlq_cache],
    circuit_breaker: [enabled: true, threshold: 5]

  @impl Broadway
  def handle_message(:default, message, context) do
    domain = extract_domain(message.data)
    Broadway.Message.put_batcher(message, domain)
  end

  @impl Broadway
  def handle_batch(:osint, messages, batch_info, context) do
    # Batch processing
    messages
  end
end
```

**Generated Code**:
- `use Broadway` delegation
- `start_link/1` with configuration merging
- `child_spec/1` for supervision
- `inject_events/1` for manual injection
- `stats/0` for monitoring
- Default `handle_message/3`, `handle_batch/4`, `handle_failed/2`

### 5. Flow Integration DSL

**Module**: `PrismaticMycelialNx.DependencyGraph.FlowIntegration`

**Purpose**: Dependency-aware parallel processing with Flow.

```elixir
defmodule MyFlowPipeline do
  use PrismaticMycelialNx.DependencyGraph.FlowIntegration.Broadway,
    name: :dependency_pipeline,
    graph: MyDependencyGraph

  @impl Broadway
  def handle_message(:default, message, _context) do
    # Process module in dependency order
    processed = compile_module(message.data.module)
    Broadway.Message.put_data(message, processed)
  end
end

# Flow operations
modules
|> Flow.from_enumerable()
|> FlowIntegration.filter_affected(graph, changed_modules)
|> FlowIntegration.process_in_dependency_order(graph, &compile_module/1)
|> Enum.to_list()
```

---

## Behaviour-Based Extensibility

### Core Behaviours

| Behaviour | Module | Callbacks |
|-----------|--------|-----------|
| Storage | `PrismaticCore.Behaviour.Storage` | `get/2`, `put/3`, `delete/2`, `exists?/2`, `health_check/1`, `stats/1` |
| LLM | `PrismaticCore.Behaviour.LLM` | `chat/3`, `stream/3`, `embed/2`, `health_check/1`, `list_models/1` |
| Agent | `PrismaticCore.Behaviour.Agent` | `start_link/1`, `handle_task/2`, `get_capabilities/1`, `health_check/1`, `get_status/1` |
| Distribution | `PrismaticMonteCarlo.Core.Behaviours.Distribution` | `new/1`, `sample/1`, `pdf/2`, `cdf/2`, `mean/1`, `variance/1` |
| Sampler | `PrismaticMonteCarlo.Core.Behaviours.Sampler` | `sample/2`, `sample_n/3`, `strategy_name/0` |
| Estimator | `PrismaticMonteCarlo.Core.Behaviours.Estimator` | `estimate/2`, `confidence_interval/2`, `standard_error/1` |
| RiskMetric | `PrismaticMonteCarlo.Core.Behaviours.RiskMetric` | `value_at_risk/2`, `expected_shortfall/2`, `sharpe_ratio/2` |
| Convergence | `PrismaticMonteCarlo.Core.Behaviours.Convergence` | `converged?/2`, `convergence_metric/1`, `optimal_iterations/2` |

### Implementing a Behaviour

```elixir
defmodule MyCustomStorage do
  @behaviour PrismaticCore.Behaviour.Storage
  use PrismaticCore.Behaviour.Storage  # Gets default implementations

  @impl true
  def get(adapter, key) do
    case :ets.lookup(adapter.table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def put(adapter, key, value) do
    :ets.insert(adapter.table, {key, value})
    :ok
  end

  @impl true
  def delete(adapter, key) do
    :ets.delete(adapter.table, key)
    :ok
  end

  # ... other implementations
end
```

---

## Testing Macros

### 1. Contract Test Macro

**Module**: `PrismaticStorageCore.ContractTest`

**Purpose**: Verify adapter compliance with trait contracts.

```elixir
defmodule MyAdapterTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: MyAdapter,
    traits: [Storable, Queryable],
    adapter_opts: [config: %{timeout: 5000}]

  # Additional tests can be added
  test "custom behavior", %{adapter: adapter} do
    # Custom assertions
  end
end
```

**Generated Tests**:
- **Storable**: `put then get returns same value`, `get non-existent key returns error`, `delete removes key`, `batch operations work correctly`
- **Queryable**: `query with :all returns all items`, `count returns non-negative integer`, `query with filter works correctly`
- **Streamable**: `stream returns enumerable`, `stream can be enumerated`
- **Transactional**: `transaction executes function`, `transaction rollback on error`
- **Observable**: `subscribe returns subscription`, `emit_event executes without error`

### 2. Contract Test Macro (Mycelial NX)

**Module**: `PrismaticMycelialNx.Testing.Macros.ContractTest`

**Purpose**: Verify module contracts and documentation.

```elixir
defmodule MyModuleContractTest do
  use PrismaticMycelialNx.Testing.Macros.ContractTest,
    module: MyModule,
    required_functions: [
      {:start_link, 1},
      {:stop, 1},
      {:get, 2}
    ],
    behaviours: [GenServer],
    check_docs: true,
    check_specs: true
end
```

**Generated Tests**:
- Function export verification
- Behaviour implementation check
- `@moduledoc` presence
- `@spec` presence for required functions

### 3. CRDT Property Test Macro

**Module**: `PrismaticMycelialNx.Testing.Macros.CRDTPropertyTest`

**Purpose**: Property-based testing for CRDT implementations.

```elixir
defmodule MyCRDTTest do
  use PrismaticMycelialNx.Testing.Macros.CRDTPropertyTest,
    module: MyGCounter,
    operations: [:increment, :merge],
    properties: [:commutativity, :associativity, :idempotence]
end
```

### 4. Adapter Property Test Macro

**Module**: `PrismaticStorageCore.AdapterPropertyTest`

**Purpose**: Property-based testing for storage adapters.

```elixir
defmodule MyAdapterPropertyTest do
  use ExUnit.Case
  use PrismaticStorageCore.AdapterPropertyTest,
    adapter_module: MyAdapter,
    generators: [
      key: &generate_key/0,
      value: &generate_value/0
    ]

  property "put then get maintains data integrity" do
    forall {key, value} <- {key_generator(), value_generator()} do
      adapter = MyAdapter.new()
      :ok = MyAdapter.put(adapter, key, value)
      {:ok, retrieved} = MyAdapter.get(adapter, key)
      retrieved == value
    end
  end
end
```

---

## Integration Patterns

### Flow/Broadway Integration

```elixir
# Flow-based parallel processing
defmodule ParallelProcessor do
  use PrismaticMycelialNx.DependencyGraph.FlowIntegration

  def process(modules, graph, changed) do
    modules
    |> Flow.from_enumerable(stages: System.schedulers_online())
    |> filter_affected(graph, changed)
    |> process_in_dependency_order(graph, &compile/1)
    |> aggregate_by_app(&count_errors/2)
    |> Enum.to_list()
  end
end

# Broadway-based event processing
defmodule EventProcessor do
  use PrismaticMycelialNx.Broadway.Pipeline,
    name: :event_processor,
    processors: [default: [concurrency: 8]]

  @impl Broadway
  def handle_message(:default, message, _context) do
    # Process message
    message
  end
end
```

### Macro-Generated Code Quality

All macro-generated code follows these quality standards:

1. **Type Specifications**: Generated functions include `@spec`
2. **Documentation**: Generated functions include `@doc`
3. **Overridable**: Key functions are marked `defoverridable`
4. **Compile-Time Validation**: Invalid configurations cause compile errors
5. **Introspection**: Runtime access to configuration via `__info__` functions

```elixir
# Example: Storage adapter introspection
MyAdapter.__adapter_traits__()   # => [Storable, Queryable]
MyAdapter.__adapter_config__()   # => [traits: [...], verify_at_compile_time: true]

# Example: Pipeline introspection
MyPipeline.list_pipelines()      # => [:osint_processor]
MyPipeline.get_pipeline(:osint_processor)  # => %{name: :osint_processor, stages: [...]}

# Example: Trait introspection
MyTrait.__trait_info__()         # => %{trait_type: :cognitive, base_strength: 80, ...}
```

---

## Performance Considerations

### Compile-Time vs Runtime

| Operation | Time | Location |
|-----------|------|----------|
| Macro expansion | Compile | Once per module |
| Behaviour verification | Compile | Once per module |
| Protocol dispatch | Runtime | Per call (~ns overhead) |
| Dynamic registration | Runtime | Per registration |
| Pipeline startup | Runtime | Per pipeline start |

### Optimization Techniques

1. **Compile-Time Computation**
   ```elixir
   # Computed at compile time
   @pipeline_defs Module.get_attribute(__MODULE__, :pipeline_definitions)

   # Fast runtime access
   def get_pipeline(name), do: Map.get(@pipeline_defs, name)
   ```

2. **ETS for Runtime State**
   ```elixir
   # Fast concurrent reads
   :ets.new(:registry, [:named_table, read_concurrency: true])
   ```

3. **Protocol Consolidation**
   ```elixir
   # In mix.exs for production
   def project do
     [consolidate_protocols: Mix.env() == :prod]
   end
   ```

---

## Extension Guide

### Creating a New Macro System

```elixir
defmodule MyCustomDSL do
  @moduledoc """
  Custom DSL for defining X components.
  """

  # 1. Define __using__ macro
  defmacro __using__(_opts) do
    quote do
      import MyCustomDSL

      # Register accumulating attributes
      Module.register_attribute(__MODULE__, :components, accumulate: true)

      # Register before_compile hook
      @before_compile MyCustomDSL
    end
  end

  # 2. Define DSL macros
  defmacro component(name, opts \\ [], do: block) do
    quote do
      @components {unquote(name), unquote(opts), unquote(Macro.escape(block))}
    end
  end

  # 3. Define before_compile hook
  defmacro __before_compile__(env) do
    components = Module.get_attribute(env.module, :components) || []

    # Generate functions from accumulated components
    functions = Enum.map(components, fn {name, opts, block} ->
      quote do
        def get_component(unquote(name)) do
          %{
            name: unquote(name),
            config: unquote(opts),
            implementation: unquote(block)
          }
        end
      end
    end)

    quote do
      unquote_splicing(functions)

      def list_components do
        unquote(Enum.map(components, fn {name, _, _} -> name end))
      end
    end
  end
end
```

### Creating a New Behaviour

```elixir
defmodule MyCustomBehaviour do
  @moduledoc """
  Behaviour for custom components.
  """

  # 1. Define types
  @type t :: struct()
  @type result :: {:ok, term()} | {:error, term()}

  # 2. Define required callbacks
  @callback init(keyword()) :: {:ok, t()} | {:error, term()}
  @callback process(t(), term()) :: result()
  @callback cleanup(t()) :: :ok

  # 3. Define optional callbacks
  @callback validate(t()) :: :ok | {:error, term()}
  @optional_callbacks [validate: 1]

  # 4. Provide default implementations via __using__
  defmacro __using__(_opts) do
    quote do
      @behaviour MyCustomBehaviour

      # Default implementation for optional callback
      @impl true
      def validate(_state), do: :ok

      defoverridable validate: 1
    end
  end
end
```

---

## API Reference

### Core Macros

| Module | Macro | Purpose |
|--------|-------|---------|
| `PrismaticStorageCore.Adapter` | `__using__/1` | Storage adapter with traits |
| `PrismaticTraits.TraitBehaviour` | `__using__/1` | Personality trait definition |
| `PrismaticCore.Behaviour.Agent` | `__using__/1` | Agent with task handling |
| `PrismaticMonteCarlo.Core.Behaviours.Distribution` | `__using__/1` | Probability distribution |
| `PrismaticNabla.Levels.LevelBehaviour` | `__using__/1` | NABLA processing level |

### DSL Macros

| Module | Macro | Purpose |
|--------|-------|---------|
| `PrismaticMycelialNx.Meta.PipelineDSL` | `pipeline/2` | Define pipeline |
| `PrismaticMycelialNx.Meta.PipelineDSL` | `producer/2`, `processor/2`, `consumer/2` | Define stages |
| `PrismaticMycelialNx.Meta.PipelineDSL` | `router/2`, `route/2` | Define routing |
| `PrismaticMycelialNx.Evolution.DSL` | `evolution/2` | Define evolution |
| `PrismaticMycelialNx.Evolution.DSL` | `step/3` | Define evolution step |
| `PrismaticMycelialNx.Evolution.DSL` | `parallel/2` | Define parallel group |
| `Prismatic.Prompts.DSL` | `defprompt/3` | Define prompt |
| `PrismaticMycelialNx.Broadway.Pipeline` | `__using__/1` | Broadway pipeline |

### Testing Macros

| Module | Macro | Purpose |
|--------|-------|---------|
| `PrismaticStorageCore.ContractTest` | `__using__/1` | Trait contract tests |
| `PrismaticMycelialNx.Testing.Macros.ContractTest` | `__using__/1` | Module contract tests |
| `PrismaticMycelialNx.Testing.Macros.CRDTPropertyTest` | `__using__/1` | CRDT property tests |
| `PrismaticStorageCore.AdapterPropertyTest` | `__using__/1` | Adapter property tests |

---

## Conclusion

The Prismatic Platform Metaprogramming Framework provides a comprehensive, type-safe, and extensible foundation for building complex components. Key features:

1. **60+ `__using__` macros** across the platform
2. **5 complete DSL systems** for pipelines, evolution, prompts, and processing
3. **25+ behaviour definitions** for consistent interfaces
4. **4 testing macro systems** for contract and property verification
5. **Protocol-based extensibility** for runtime polymorphism
6. **Compile-time validation** for early error detection

The framework follows Elixir best practices and OTP design principles, enabling developers to build robust, maintainable, and high-performance applications.

---

**Document Version**: 1.0.0
**Framework Version**: 7.1.0
**Last Updated**: 2026-01-26

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
