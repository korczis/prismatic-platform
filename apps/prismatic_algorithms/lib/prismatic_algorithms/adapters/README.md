# Integration Adapters - Clean Architecture Boundary Management

**Architectural foundation for bridging pure functional algorithms with stateful platform systems while preserving computational purity and system reliability**

## Abstract

The `adapters/` module provides **clean architecture boundary management** following **Hexagonal Architecture** (Ports and Adapters) and **Clean Architecture** principles. It implements **interface segregation** and **dependency inversion** to bridge the pure functional algorithm core with stateful platform systems while maintaining **computational purity**, **fault isolation**, and **testability guarantees**.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                      HEXAGONAL ARCHITECTURE BOUNDARY                        │
│                                                                             │
│   Platform World        Adapter Layer       Pure Algorithm Core            │
│   ┌──────────────┐      ┌──────────────┐    ┌──────────────┐              │
│   │ GenServers   │─────▶│ Type Safe    │───▶│ Nx.tensor    │              │
│   │ PubSub       │      │ Translation  │    │ Pure Funcs   │              │
│   │ ETS/Database │      │ Error Trans  │    │ Math Logic   │              │
│   │ Streaming    │      │ Resource Mgmt│    │ Deterministic│              │
│   │ HTTP/TCP     │◀─────│ Protocol     │◀───│ Stateless    │              │
│   │ File I/O     │      │ Conversion   │    │ Testable     │              │
│   └──────────────┘      └──────────────┘    └──────────────┘              │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────────│
│   │                     ARCHITECTURAL GUARANTEES                           │
│   ├─────────────────────────────────────────────────────────────────────────│
│   │ • Purity Preservation:  Core algorithms remain side-effect free       │
│   │ • Fault Isolation:      Adapter failures don't corrupt algorithm      │
│   │ • Type Safety:          Platform→Nx→Platform transformations verified │
│   │ • Resource Management:  Automatic cleanup, timeout handling           │
│   │ • Performance:          Streaming, batching, memory pool management   │
│   └─────────────────────────────────────────────────────────────────────────┘
└─────────────────────────────────────────────────────────────────────────────┘
```

## Architectural Foundation

### Hexagonal Architecture Implementation

The adapter layer implements **Robert C. Martin's Clean Architecture** with strict **dependency inversion**:

```
Core Domain (Inner) ←─ Adapters (Boundary) ←─ Platform (Outer)
```

**Dependency Rule**: Dependencies point inward only. Core algorithms know nothing about platforms, adapters, or external systems.

**Interface Segregation**: Each adapter implements specific **port interfaces** for different platform integrations.

### Clean Architecture Layers

| Layer | Responsibility | Dependency Direction | Constraints |
|-------|---------------|---------------------|-------------|
| **Core Algorithms** | Pure mathematical computation | No outward dependencies | Side-effect free, deterministic |
| **Adapter Layer** | Protocol translation, resource management | Depends on Core only | Thin boundary, no business logic |
| **Platform Layer** | I/O, persistence, networking | Depends on Adapters | External system integration |

### Design Principles

| Principle | Implementation | Enforcement |
|-----------|----------------|-------------|
| **Single Responsibility** | Each adapter handles one platform integration | Static analysis |
| **Open/Closed** | New platforms via new adapters, no core changes | Interface contracts |
| **Liskov Substitution** | Adapter interfaces are substitutable | Property testing |
| **Interface Segregation** | Fine-grained port interfaces | Module boundary analysis |
| **Dependency Inversion** | Core depends on abstractions, not concretions | Dependency graph validation |

## Module Architecture

### Core Components

| Module | Integration Domain | Protocol Type | Resource Pattern |
|--------|-------------------|---------------|------------------|
| **`adapter_behaviour.ex`** | Contract Definitions | N/A | Behaviour specification |
| **`bifurcation_adapter.ex`** | Dynamical Systems | Async Computation | Resource pooling |
| **`blackboard_adapter.ex`** | Shared Memory | Pub/Sub Messaging | ETS coordination |
| **`streaming_adapter.ex`** | Real-time Pipelines | Stream Processing | Backpressure management |
| **`persistence_adapter.ex`** | Data Storage | CRUD Operations | Connection pooling |
| **`telemetry_adapter.ex`** | Observability | Event Emission | Metric aggregation |

### Architectural Relationships

```mermaid
graph TB
    subgraph "Platform Layer"
        A[GenServer Systems]
        B[PubSub/Phoenix]
        C[ETS/Database]
        D[Stream Processors]
        E[Telemetry]
    end

    subgraph "Adapter Layer"
        F[Bifurcation Adapter]
        G[Blackboard Adapter]
        H[Streaming Adapter]
        I[Persistence Adapter]
        J[Telemetry Adapter]
    end

    subgraph "Core Algorithms"
        K[Reduction]
        L[Calibration]
        M[Drift Detection]
        N[Uncertainty]
    end

    A --> F
    B --> G
    C --> I
    D --> H
    E --> J

    F --> K
    G --> L
    H --> M
    I --> N
    J --> K
    J --> L
    J --> M
    J --> N

    subgraph "Quality Gates"
        O[Type Safety]
        P[Resource Cleanup]
        Q[Error Translation]
        R[Performance Monitoring]
    end

    F --> O
    G --> P
    H --> Q
    I --> R
```

## Bifurcation Adapter (`bifurcation_adapter.ex`)

### Theoretical Foundation

**Dynamical Systems Integration**: Connects pure mathematical **bifurcation analysis** algorithms with the platform's **GenServer-based dynamical systems** framework.

**Mathematical Bridge**: Transforms platform state representations into mathematical phase space representations for analysis.

```
Platform State ──▶ Phase Space Tensor ──▶ Bifurcation Analysis ──▶ Stability Classification
```

### Implementation Architecture

```elixir
defmodule PrismaticAlgorithms.Adapters.BifurcationAdapter do
  @behaviour PrismaticAlgorithms.Adapters.AdapterBehaviour

  @doc """
  Analyze bifurcation points in dynamical system state evolution.

  Transforms GenServer state trajectory into phase space representation,
  applies mathematical bifurcation detection, and translates results
  back to platform-specific stability classifications.
  """
  @spec analyze_stability(pid(), keyword()) :: {:ok, BifurcationResult.t()} | {:error, term()}
  def analyze_stability(system_pid, opts \\ []) do
    with {:ok, state_trajectory} <- extract_state_trajectory(system_pid, opts),
         {:ok, phase_space} <- to_phase_space_tensor(state_trajectory),
         {:ok, bifurcation_result} <- Core.Bifurcation.analyze(phase_space, opts),
         {:ok, platform_result} <- to_platform_result(bifurcation_result) do
      {:ok, platform_result}
    else
      {:error, reason} -> {:error, {:bifurcation_adapter, reason}}
    end
  end

  # Phase space transformation with numerical stability
  defp to_phase_space_tensor(trajectory) do
    try do
      tensor = trajectory
               |> Enum.map(&extract_numerical_state/1)
               |> Nx.tensor()
               |> validate_phase_space()

      {:ok, tensor}
    rescue
      e -> {:error, {:tensor_conversion, Exception.message(e)}}
    end
  end
end
```

### Advanced Features

```elixir
# Real-time bifurcation monitoring
@spec monitor_system_stability(pid(), function(), keyword()) :: {:ok, pid()}
def monitor_system_stability(target_system, callback_fn, opts \\ []) do
  monitor_opts = [
    sampling_interval: opts[:sampling_interval] || 1000,
    stability_threshold: opts[:stability_threshold] || 0.1,
    bifurcation_sensitivity: opts[:sensitivity] || 0.01
  ]

  {:ok, monitor_pid} = GenServer.start_link(__MODULE__, {
    target_system,
    callback_fn,
    monitor_opts
  })

  {:ok, monitor_pid}
end

# Parallel bifurcation analysis across system ensemble
@spec ensemble_analysis(list(pid()), keyword()) :: {:ok, EnsembleResult.t()}
def ensemble_analysis(system_pids, opts \\ []) do
  system_pids
  |> Task.async_stream(&analyze_stability(&1, opts),
     max_concurrency: opts[:max_concurrency] || System.schedulers_online())
  |> Enum.reduce({:ok, []}, &accumulate_results/2)
  |> case do
    {:ok, results} -> synthesize_ensemble_result(results)
    error -> error
  end
end
```

## Blackboard Adapter (`blackboard_adapter.ex`)

### Theoretical Foundation

**Blackboard Architecture Pattern**: Implements the classic **AI blackboard system** for multi-agent algorithm coordination, following **Engelmore & Morgan** (1988) design principles.

**Mathematical Coordination**: Enables multiple algorithms to contribute partial solutions to complex problems through **shared mathematical workspace**.

### Implementation Architecture

```elixir
defmodule PrismaticAlgorithms.Adapters.BlackboardAdapter do
  @behaviour PrismaticAlgorithms.Adapters.AdapterBehaviour

  @doc """
  Post algorithm result to shared mathematical workspace.

  Converts algorithm output to blackboard-compatible representation
  with metadata for coordination and conflict resolution.
  """
  @spec post_result(BlackboardKey.t(), term(), keyword()) ::
    {:ok, BlackboardEntry.t()} | {:error, term()}
  def post_result(key, algorithm_result, opts \\ []) do
    with {:ok, entry} <- format_blackboard_entry(algorithm_result, opts),
         {:ok, conflicts} <- detect_conflicts(key, entry),
         {:ok, resolved_entry} <- resolve_conflicts(entry, conflicts),
         :ok <- PrismaticCore.Blackboard.write(key, resolved_entry) do
      {:ok, resolved_entry}
    end
  end

  @doc """
  Retrieve algorithm inputs from blackboard with type safety.

  Automatically validates and converts blackboard data to algorithm-compatible
  Nx tensors with comprehensive error reporting.
  """
  @spec get_algorithm_input(BlackboardKey.t(), module()) ::
    {:ok, Nx.t()} | {:error, term()}
  def get_algorithm_input(key, algorithm_module) do
    with {:ok, raw_data} <- PrismaticCore.Blackboard.read(key),
         {:ok, validated_data} <- validate_input_schema(raw_data, algorithm_module),
         {:ok, tensor} <- safe_tensor_conversion(validated_data) do
      {:ok, tensor}
    end
  end
end
```

### Multi-Algorithm Coordination

```elixir
# Distributed algorithm execution via blackboard
defp coordinate_multi_algorithm_execution(problem_key, algorithms) do
  # Initialize problem workspace
  :ok = PrismaticCore.Blackboard.create_workspace(problem_key)

  # Start algorithms in parallel
  algorithm_tasks = Enum.map(algorithms, fn {module, inputs, opts} ->
    Task.async(fn ->
      with {:ok, tensor_inputs} <- get_algorithm_input(inputs, module),
           {:ok, result} <- apply(module, :compute, [tensor_inputs, opts]),
           {:ok, _} <- post_result(problem_key, result, algorithm: module) do
        {:ok, module}
      end
    end)
  end)

  # Collect and synthesize results
  results = Task.await_many(algorithm_tasks, timeout: 30_000)
  synthesize_final_solution(problem_key, results)
end
```

## Streaming Adapter (`streaming_adapter.ex`)

### Theoretical Foundation

**Stream Processing Theory**: Implements **continuous computation over infinite data streams** following **Arasu et al.** (2006) streaming data model with **windowing**, **approximation**, and **load shedding**.

**Mathematical Streaming**: Maintains **numerical stability** and **approximation bounds** for continuous algorithm execution over high-velocity data.

### Stream Processing Architecture

```elixir
defmodule PrismaticAlgorithms.Adapters.StreamingAdapter do
  @behaviour PrismaticAlgorithms.Adapters.AdapterBehaviour

  @doc """
  Process infinite data stream with windowed algorithm application.

  Maintains sliding window buffers, applies algorithms to windowed data,
  and manages memory/computational resources under backpressure.
  """
  @spec process_stream(Stream.t(), module(), keyword()) :: Stream.t()
  def process_stream(data_stream, algorithm_module, opts \\ []) do
    window_size = opts[:window_size] || 1000
    overlap = opts[:overlap] || 0.1
    buffer_limit = opts[:buffer_limit] || 10_000

    data_stream
    |> Stream.chunk_every(window_size, trunc(window_size * (1 - overlap)))
    |> Stream.map(&to_tensor_safe/1)
    |> Stream.filter(&tensor_valid?/1)
    |> apply_backpressure_control(buffer_limit)
    |> Stream.map(fn tensor ->
      case apply(algorithm_module, :compute, [tensor, opts]) do
        {:ok, result} -> {:ok, from_tensor_safe(result)}
        {:error, reason} -> {:error, {:streaming_computation, reason}}
      end
    end)
    |> Stream.filter(&match?({:ok, _}, &1))
    |> Stream.map(fn {:ok, result} -> result end)
  end

  # Backpressure management with load shedding
  defp apply_backpressure_control(stream, buffer_limit) do
    Stream.transform(stream, %{buffer: [], count: 0}, fn
      element, %{buffer: buffer, count: count} = acc ->
        if count >= buffer_limit do
          # Load shedding: drop oldest elements
          new_buffer = Enum.drop(buffer, div(buffer_limit, 4))
          {[element], %{buffer: new_buffer ++ [element], count: length(new_buffer) + 1}}
        else
          {[element], %{acc | buffer: buffer ++ [element], count: count + 1}}
        end
    end)
  end
end
```

### Advanced Streaming Features

```elixir
# Approximate streaming algorithms with error bounds
@spec approximate_stream_processing(Stream.t(), module(), keyword()) ::
  {Stream.t(), ErrorBounds.t()}
def approximate_stream_processing(stream, algorithm_module, opts \\ []) do
  approximation_level = opts[:approximation_level] || 0.01
  confidence_interval = opts[:confidence] || 0.95

  {processed_stream, error_accumulator} = stream
  |> Stream.map(fn batch ->
    case apply_approximate_algorithm(algorithm_module, batch, approximation_level) do
      {:ok, result, error_bound} -> {{:ok, result}, error_bound}
      {:error, reason} -> {{:error, reason}, nil}
    end
  end)
  |> Enum.unzip()

  error_bounds = compute_cumulative_error_bounds(error_accumulator, confidence_interval)
  {processed_stream, error_bounds}
end

# Real-time drift detection via streaming
@spec streaming_drift_detection(Stream.t(), Nx.t(), keyword()) :: Stream.t()
def streaming_drift_detection(data_stream, baseline_tensor, opts \\ []) do
  data_stream
  |> process_stream(PrismaticAlgorithms.Drift,
     reference_distribution: baseline_tensor,
     window_size: opts[:window_size] || 1000,
     drift_threshold: opts[:threshold] || 0.05)
  |> Stream.map(fn drift_result ->
    %{
      timestamp: System.system_time(:millisecond),
      drift_detected: drift_result.detected,
      drift_magnitude: drift_result.magnitude,
      confidence: drift_result.confidence
    }
  end)
end
```

## Performance Characteristics

### Computational Complexity

```
Adapter Operations Complexity Analysis:
┌─────────────────────────────────────────────┐
│ Operation              │ Time      │ Space  │
│────────────────────────┼───────────┼────────│
│ Type conversion        │ O(n)      │ O(n)   │
│ Error boundary wrap    │ O(1)      │ O(1)   │
│ Resource cleanup       │ O(k)      │ O(1)   │
│ Stream window buffer   │ O(w)      │ O(w)   │
│ Blackboard write       │ O(log m)  │ O(s)   │
│ Bifurcation analysis   │ O(n²)     │ O(n)   │
│ Protocol translation   │ O(p)      │ O(p)   │
└─────────────────────────────────────────────┘

Legend: n=data_size, k=resources, w=window, m=entries, s=entry_size, p=protocol_size
```

### Memory Management Patterns

| Pattern | Description | Implementation |
|---------|-------------|----------------|
| **Resource Pooling** | Pre-allocated conversion buffers | Pool supervision with GenServer |
| **Streaming Windows** | Bounded memory for infinite streams | Circular buffer with overflow handling |
| **Lazy Evaluation** | Convert only when needed | Stream transformations with on-demand execution |
| **Cleanup Handlers** | Automatic resource deallocation | Process linking with exit signal handling |

## Testing Strategies

### Boundary Testing

```elixir
# Contract testing for adapter interfaces
defmodule AdapterContractTest do
  use ExUnit.Case, async: true
  use PropCheck

  property "adapter preserves algorithm semantics" do
    forall {algorithm_input, expected_output} <- algorithm_test_case() do
      # Direct algorithm call
      {:ok, direct_result} = PrismaticAlgorithms.SomeModule.compute(algorithm_input)

      # Via adapter
      {:ok, adapter_result} = SomeAdapter.process(
        to_platform_format(algorithm_input)
      )

      # Results should be equivalent within numerical precision
      tensors_approximately_equal?(direct_result, adapter_result, 1.0e-12)
    end
  end

  property "adapter handles platform errors gracefully" do
    forall error_condition <- error_conditions() do
      result = inject_platform_error_and_call_adapter(error_condition)

      # Should not crash and should provide actionable error info
      assert match?({:error, {_adapter_name, _detailed_reason}}, result)
    end
  end
end
```

### Integration Testing

```elixir
# Full integration test with real platform components
defmodule IntegrationTest do
  use ExUnit.Case

  @moduletag :integration

  test "blackboard adapter enables multi-algorithm coordination" do
    problem_key = "test_problem_#{System.unique_integer([:positive])}"

    # Set up algorithms
    algorithms = [
      {PrismaticAlgorithms.Reduction.PCA, :input_a, n_components: 5},
      {PrismaticAlgorithms.Calibration.Platt, :input_b, max_iterations: 100},
      {PrismaticAlgorithms.Drift.PSI, :input_c, threshold: 0.05}
    ]

    # Execute coordinated computation
    {:ok, final_result} = BlackboardAdapter.coordinate_computation(
      problem_key, algorithms, timeout: 10_000
    )

    # Verify integration
    assert %{
      pca_result: %{components: components},
      calibration: %{model: platt_model},
      drift_analysis: %{psi_score: psi_score}
    } = final_result

    assert Nx.shape(components) == {_, 5}  # PCA preserved n_components
    assert platt_model.convergence_info.converged == true
    assert is_float(psi_score) and psi_score >= 0
  end
end
```

### Property-Based Testing

```elixir
# Mathematical properties preserved across adapter boundaries
property "type safety across all adapters" do
  forall {adapter_module, platform_input} <- adapter_input_pairs() do
    result = apply(adapter_module, :process, [platform_input])

    case result do
      {:ok, value} ->
        # Output should be valid Nx tensor or convertible to one
        assert valid_mathematical_result?(value)

      {:error, {adapter_name, reason}} ->
        # Error should be properly categorized and actionable
        assert is_atom(adapter_name)
        assert is_binary(reason) or is_atom(reason)
    end
  end
end

property "resource cleanup under failure conditions" do
  forall failure_scenario <- failure_scenarios() do
    initial_resources = count_system_resources()

    # This should fail but not leak resources
    _result = execute_adapter_with_injected_failure(failure_scenario)

    # Give time for cleanup
    :timer.sleep(100)
    final_resources = count_system_resources()

    # No resource leaks
    assert final_resources <= initial_resources + resource_tolerance()
  end
end
```

## Enterprise Integration Patterns

### Circuit Breaker Pattern

```elixir
defmodule ResilientAdapter do
  def call_algorithm_with_circuit_breaker(algorithm_module, input, opts \\ []) do
    circuit_breaker_opts = [
      failure_threshold: opts[:failure_threshold] || 5,
      recovery_time: opts[:recovery_time] || 30_000,
      timeout: opts[:timeout] || 5_000
    ]

    CircuitBreaker.call(
      {algorithm_module, input},
      circuit_breaker_opts,
      fn ->
        with {:ok, tensor_input} <- safe_conversion(input),
             {:ok, result} <- apply(algorithm_module, :compute, [tensor_input, opts]),
             {:ok, platform_result} <- safe_back_conversion(result) do
          {:ok, platform_result}
        end
      end
    )
  end
end
```

### Saga Pattern for Distributed Algorithms

```elixir
defmodule DistributedAlgorithmSaga do
  def execute_distributed_computation(computation_plan, opts \\ []) do
    saga = Saga.new()

    Enum.reduce(computation_plan, {:ok, saga}, fn
      {algorithm, inputs, compensation}, {:ok, current_saga} ->
        step = fn ->
          with {:ok, tensor_inputs} <- safe_conversion(inputs),
               {:ok, result} <- apply(algorithm, :compute, [tensor_inputs, opts]) do
            {:ok, result}
          end
        end

        compensation_step = fn _partial_result ->
          # Compensating action for rollback
          apply(compensation, :rollback, [inputs])
        end

        Saga.add_step(current_saga, step, compensation_step)

      _, error ->
        error
    end)
    |> case do
      {:ok, final_saga} -> Saga.execute(final_saga)
      error -> error
    end
  end
end
```

## Related Documentation

### Core Architecture
- **[Core](../core/README.md)** - Pure functional mathematical foundations used by adapters
- **[Backend](../backend/README.md)** - Computational backend optimization for adapter-wrapped algorithms

### Algorithm Domains
- **[Calibration](../calibration/README.md)** - Probability calibration algorithms exposed via adapters
- **[Preprocessing](../preprocessing/README.md)** - Data transformation algorithms for streaming adapters

### Platform Integration
- **[PrismaticAlgorithms](../README.md)** - Main algorithms library overview and platform integration

## References

### Architectural Patterns
- **Martin, R.C.** (2017). *Clean Architecture: A Craftsman's Guide to Software Structure and Design*. Prentice Hall
- **Fowler, M.** (2002). *Patterns of Enterprise Application Architecture*. Addison-Wesley
- **Gamma, E. et al.** (1994). *Design Patterns: Elements of Reusable Object-Oriented Software*. Addison-Wesley

### Streaming Systems
- **Arasu, A., Babcock, B., Babu, S.** (2006). *The CQL continuous query language: semantic foundations and query execution*. VLDB Journal
- **Akidau, T. et al.** (2015). *The Dataflow Model: A Practical Approach to Balancing Correctness, Latency, and Cost*. VLDB

### Distributed Systems
- **Engelmore, R. & Morgan, T.** (1988). *Blackboard Systems*. Addison-Wesley
- **Hohpe, G. & Woolf, B.** (2003). *Enterprise Integration Patterns*. Addison-Wesley

### Software Architecture Theory
- **Bass, L., Clements, P., Kazman, R.** (2012). *Software Architecture in Practice*, 3rd Ed. SEI Series
- **Taylor, R.N. et al.** (2009). *Software Architecture: Foundations, Theory, and Practice*. Wiley

---

**Design Philosophy**: **Clean Boundaries** - Preserve computational purity while enabling seamless platform integration through principled architectural patterns.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
