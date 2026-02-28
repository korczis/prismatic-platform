# Orchestrator Development Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [Development Setup](#development-setup)
2. [Adding New Job Types](#adding-new-job-types)
3. [Extending Artifact Types](#extending-artifact-types)
4. [Custom Executors](#custom-executors)
5. [Testing Strategies](#testing-strategies)
6. [Debugging Techniques](#debugging-techniques)
7. [Code Contribution Guidelines](#code-contribution-guidelines)
8. [Performance Optimization](#performance-optimization)

---

## Development Setup

### Prerequisites

- Elixir 1.19+
- Erlang/OTP 26+
- PostgreSQL 14+ (for Investigations integration)
- Redis (for Phoenix.PubSub)
- Git

### Initial Setup

```bash
# Clone repository
git clone https://github.com/your-org/prismatic-platform
cd prismatic-platform

# Install dependencies
mix deps.get

# Setup database
mix ecto.create
mix ecto.migrate

# Create orchestrator directories
mkdir -p priv/orchestrator/events
mkdir -p priv/orchestrator/snapshots

# Run tests to verify setup
mix test test/prismatic/orchestrator/

# Start development server
iex -S mix phx.server
```

### Development Workflow

1. **Create feature branch**:
   ```bash
   git checkout -b feature/orchestrator-custom-job-type
   ```

2. **Make changes with TDD**:
   ```bash
   # Write test first
   vim test/prismatic/orchestrator/my_feature_test.exs

   # Run test (should fail)
   mix test test/prismatic/orchestrator/my_feature_test.exs

   # Implement feature
   vim lib/prismatic/orchestrator/my_feature.ex

   # Run test (should pass)
   mix test test/prismatic/orchestrator/my_feature_test.exs
   ```

3. **Verify quality gates**:
   ```bash
   # Zero warnings
   mix compile --warnings-as-errors --force

   # All tests pass
   mix test

   # Credo checks
   mix credo --strict

   # Dialyzer (optional, time-consuming)
   mix dialyzer
   ```

4. **Commit with quality debt elimination**:
   ```bash
   # See TODO elimination requirement in CLAUDE.md
   git add .
   git commit -m "feat(orchestrator): add custom job type XYZ"
   ```

---

## Adding New Job Types

### Step 1: Define Job Type

Add new job type to `Job` module:

```elixir
# lib/prismatic/orchestrator/job.ex

@type job_type ::
  :ir_analysis
  | :pvm_workflow
  | :hybrid_execution
  | :blackboard_operation
  | :knowledge_saver
  | :custom_data_processing  # NEW
```

### Step 2: Add Job Planning Logic

Implement planning function in `Orchestrator` module:

```elixir
# lib/prismatic/orchestrator.ex

defp plan_execution(session, %{type: "custom_data_processing"} = request) do
  plan_custom_data_processing_jobs(session, request)
end

defp plan_custom_data_processing_jobs(session, request) do
  [
    create_job(session.id, 1, :data_validation, request.payload),
    create_job(session.id, 2, :custom_data_processing, request.payload),
    create_job(session.id, 3, :result_aggregation, request.payload)
  ]
end
```

### Step 3: Implement Job Execution Handler

Add execution logic:

```elixir
# lib/prismatic/orchestrator.ex

defp execute_job_by_type(%Job{type: :custom_data_processing} = job, state) do
  Logger.info("Executing custom data processing for job #{job.id}")

  # Call custom executor
  {:ok, result} = MyApp.CustomDataProcessor.execute(job.payload, state)

  # Create artifacts
  artifact = create_artifact(
    job.session_id,
    job.id,
    1,
    :custom_processing_result,
    result
  )

  {result, [artifact]}
end
```

### Step 4: Create Custom Executor

Implement executor module:

```elixir
# lib/prismatic/orchestrator/custom_data_processor.ex

defmodule Prismatic.Orchestrator.CustomDataProcessor do
  @moduledoc """
  Custom data processing executor for specialized data workflows.
  """

  require Logger

  @spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
  def execute(payload, state) do
    Logger.info("CustomDataProcessor: Starting execution")

    # Validate payload
    with :ok <- validate_payload(payload) do
      # Execute custom processing
      result = perform_processing(payload, state)

      Logger.info("CustomDataProcessor: Execution complete")
      {:ok, result}
    end
  end

  defp validate_payload(payload) do
    required_fields = [:data_source, :processing_rules]

    case Enum.find(required_fields, fn field -> not Map.has_key?(payload, field) end) do
      nil -> :ok
      missing -> {:error, {:missing_field, missing}}
    end
  end

  defp perform_processing(payload, state) do
    # Custom processing logic
    data = fetch_data_from_source(payload.data_source)

    processed_data = payload.processing_rules
      |> Enum.reduce(data, fn rule, acc ->
        apply_rule(rule, acc)
      end)

    %{
      processed_data: processed_data,
      processing_rules_applied: length(payload.processing_rules),
      processing_timestamp: DateTime.utc_now()
    }
  end

  defp fetch_data_from_source(source) do
    # Implement data fetching
  end

  defp apply_rule(rule, data) do
    # Implement rule application
  end
end
```

### Step 5: Write Tests

Create comprehensive tests:

```elixir
# test/prismatic/orchestrator/custom_data_processor_test.exs

defmodule Prismatic.Orchestrator.CustomDataProcessorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.CustomDataProcessor

  describe "execute/2" do
    test "successfully processes valid payload" do
      payload = %{
        data_source: "test_source",
        processing_rules: [
          %{type: "filter", condition: "value > 10"},
          %{type: "transform", function: "uppercase"}
        ]
      }

      state = %{session_id: "test-session"}

      assert {:ok, result} = CustomDataProcessor.execute(payload, state)
      assert Map.has_key?(result, :processed_data)
      assert result.processing_rules_applied == 2
    end

    test "returns error for missing required fields" do
      payload = %{data_source: "test_source"}
      state = %{}

      assert {:error, {:missing_field, :processing_rules}} =
        CustomDataProcessor.execute(payload, state)
    end
  end
end
```

### Step 6: Integration Test

Test full orchestration flow:

```elixir
# test/prismatic/orchestrator_test.exs

test "custom_data_processing request type" do
  request = %{
    type: "custom_data_processing",
    payload: %{
      data_source: "test_source",
      processing_rules: [%{type: "filter", condition: "value > 10"}]
    },
    context: %{user: "test_user"}
  }

  assert {:ok, result} = Orchestrator.dispatch(request)
  assert result.session.status == :completed
  assert length(result.jobs) == 3

  # Verify custom job executed
  custom_job = Enum.find(result.jobs, &(&1.type == :custom_data_processing))
  assert custom_job.status == :completed

  # Verify artifact created
  custom_artifact = Enum.find(result.artifacts, &(&1.type == :custom_processing_result))
  assert custom_artifact != nil
end
```

---

## Extending Artifact Types

### Step 1: Add Artifact Type

Add to artifact types list:

```elixir
# lib/prismatic/orchestrator/artifact.ex

@artifact_types [
  :ir_result,
  :pvm_result,
  :session_metadata,
  :job_metadata,
  :error_context,
  :telemetry_data,
  :audit_trail,
  :validation_result,
  :custom_processing_result  # NEW
]
```

### Step 2: Create Specialized Constructor

Add helper function for artifact creation:

```elixir
# lib/prismatic/orchestrator/artifact.ex

@doc """
Create artifact from custom processing result.

Specialized constructor for custom data processing artifacts.
"""
@spec from_custom_processing_result(String.t(), non_neg_integer(), term(), map()) :: t()
def from_custom_processing_result(job_id, seq, result, execution_metadata) do
  metadata = Map.merge(execution_metadata, %{
    artifact_source: "CustomDataProcessor",
    data_type: "custom_processing_result",
    schema_version: "1.0"
  })

  new(job_id, seq, :custom_processing_result, result, metadata)
end
```

### Step 3: Use in Executor

Update executor to use specialized constructor:

```elixir
# lib/prismatic/orchestrator/custom_data_processor.ex

defp create_result_artifact(job, result) do
  metadata = %{
    execution_time_ms: 1234,
    processor_version: "1.0.0"
  }

  Artifact.from_custom_processing_result(
    job.id,
    1,
    result,
    metadata
  )
end
```

### Step 4: Add Validation

Extend artifact validation if needed:

```elixir
# lib/prismatic/orchestrator/artifact.ex

defp validate_artifact_data(%{type: :custom_processing_result, data: data}) do
  required_fields = [:processed_data, :processing_rules_applied]

  case Enum.find(required_fields, fn field -> not Map.has_key?(data, field) end) do
    nil -> :ok
    missing -> {:error, {:missing_data_field, missing}}
  end
end
```

---

## Custom Executors

### Executor Template

Use this template for new executors:

```elixir
defmodule Prismatic.Orchestrator.MyCustomExecutor do
  @moduledoc """
  Custom executor for [describe purpose].

  ## Features

  - Feature 1
  - Feature 2

  ## Usage

      payload = %{...}
      context = %{...}

      {:ok, result} = MyCustomExecutor.execute(payload, context)
  """

  require Logger

  alias Prismatic.Orchestrator.{EventWriter, BlackboardCoordinator}

  @doc """
  Execute custom processing with payload and context.

  ## Parameters

    * `payload` - Execution payload (map)
    * `context` - Execution context (session_id, user, etc.)

  ## Returns

    * `{:ok, result}` on success
    * `{:error, reason}` on failure
  """
  @spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
  def execute(payload, context) do
    session_id = extract_session_id(context)

    Logger.info("MyCustomExecutor: Starting execution for session #{session_id}")

    # Write event
    EventWriter.write_event(
      :custom_execution_started,
      session_id,
      %{payload: payload, context: context}
    )

    try do
      # Measure execution time
      start_time = System.monotonic_time(:millisecond)

      # Validate payload
      with :ok <- validate_payload(payload) do
        # Execute custom logic
        result = perform_execution(payload, context)

        end_time = System.monotonic_time(:millisecond)
        execution_time_ms = end_time - start_time

        # Add execution metadata
        enriched_result = add_execution_metadata(result, execution_time_ms)

        # Write completion event
        EventWriter.write_event(
          :custom_execution_completed,
          session_id,
          %{execution_time_ms: execution_time_ms}
        )

        # Create Blackboard frame (optional)
        BlackboardCoordinator.create_frame(
          :custom_execution_completed,
          session_id,
          %{result: enriched_result, execution_time_ms: execution_time_ms}
        )

        Logger.info("MyCustomExecutor: Execution completed in #{execution_time_ms}ms")

        {:ok, enriched_result}
      end
    rescue
      error ->
        Logger.error("MyCustomExecutor: Execution failed: #{inspect(error)}")

        # Write error event
        EventWriter.write_event(
          :error_occurred,
          session_id,
          %{error: inspect(error)}
        )

        {:error, error}
    end
  end

  # Private functions

  defp extract_session_id(%{session_id: session_id}), do: session_id
  defp extract_session_id(session_id) when is_binary(session_id), do: session_id
  defp extract_session_id(_), do: "unknown-session"

  defp validate_payload(payload) when is_map(payload) do
    # Implement validation logic
    :ok
  end

  defp perform_execution(payload, context) do
    # Implement execution logic
    %{
      status: "completed",
      data: "processed data"
    }
  end

  defp add_execution_metadata(result, execution_time_ms) do
    Map.merge(result, %{
      execution_metadata: %{
        execution_time_ms: execution_time_ms,
        executed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        processor: "MyCustomExecutor",
        version: "1.0.0"
      }
    })
  end
end
```

### Executor Best Practices

1. **Always validate inputs**:
   ```elixir
   with :ok <- validate_payload(payload),
        :ok <- validate_context(context) do
     # Execute
   end
   ```

2. **Measure execution time**:
   ```elixir
   start_time = System.monotonic_time(:millisecond)
   # ... execution
   end_time = System.monotonic_time(:millisecond)
   execution_time_ms = end_time - start_time
   ```

3. **Write events**:
   ```elixir
   EventWriter.write_event(:custom_event, session_id, %{...})
   ```

4. **Create Blackboard frames** (for coordination):
   ```elixir
   BlackboardCoordinator.create_frame(:custom_frame, session_id, %{...})
   ```

5. **Handle errors gracefully**:
   ```elixir
   try do
     # Execution
   rescue
     error ->
       Logger.error("Execution failed: #{inspect(error)}")
       {:error, error}
   end
   ```

6. **Add execution metadata**:
   ```elixir
   %{
     result: actual_result,
     execution_metadata: %{
       execution_time_ms: ...,
       executed_at: ...,
       processor: "ExecutorName",
       version: "1.0.0"
     }
   }
   ```

---

## Testing Strategies

### Unit Testing

Test individual components in isolation:

```elixir
defmodule Prismatic.Orchestrator.SessionTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.Session

  describe "new/3" do
    test "creates session with deterministic ID" do
      request = %{type: "test"}
      metadata = %{priority: :high}
      context = %{user: "test"}

      session1 = Session.new(request, metadata, context)
      session2 = Session.new(request, metadata, context)

      # Deterministic ID generation
      assert session1.id == session2.id
    end

    test "truncates timestamps to seconds" do
      session = Session.new(%{type: "test"}, %{}, %{})

      # Microseconds should be 0
      assert session.created_at.microsecond == {0, 0}
    end
  end

  describe "update_status/2" do
    test "sets completion timestamp for terminal statuses" do
      session = Session.new(%{type: "test"}, %{}, %{})

      completed_session = Session.update_status(session, :completed)

      assert completed_session.status == :completed
      assert completed_session.completed_at != nil
    end
  end

  describe "validate/1" do
    test "validates session consistency" do
      valid_session = Session.new(%{type: "test"}, %{}, %{})
      assert Session.validate(valid_session) == :ok

      invalid_session = %{valid_session | status: :completed, completed_at: nil}
      assert {:error, :completed_without_timestamp} = Session.validate(invalid_session)
    end
  end
end
```

### Integration Testing

Test complete orchestration flows:

```elixir
defmodule Prismatic.OrchestratorIntegrationTest do
  use ExUnit.Case

  alias Prismatic.Orchestrator
  alias Prismatic.Orchestrator.{EventWriter, BlackboardCoordinator}

  setup do
    # Clean up before each test
    session_id = "test-session-#{:rand.uniform(1000000)}"

    on_exit(fn ->
      # Clean up after test
      EventWriter.flush()
      BlackboardCoordinator.clear_frames(session_id)
    end)

    {:ok, session_id: session_id}
  end

  test "full orchestration flow", %{session_id: _session_id} do
    request = %{
      type: "ir_analysis",
      payload: %{target: "example.com"},
      context: %{user: "test"}
    }

    # Execute orchestration
    assert {:ok, result} = Orchestrator.dispatch(request)

    # Verify session
    assert result.session.status == :completed
    assert result.session.id != nil

    # Verify jobs
    assert length(result.jobs) > 0
    assert Enum.all?(result.jobs, &(&1.status in [:completed, :failed]))

    # Verify artifacts
    assert length(result.artifacts) > 0

    # Verify event log
    {:ok, events} = EventWriter.get_events(result.session.id)
    assert length(events) > 0

    # Verify Blackboard frames
    {:ok, frames} = BlackboardCoordinator.get_frames(result.session.id)
    assert length(frames) > 0
  end
end
```

### Property-Based Testing

Use StreamData for generative testing:

```elixir
defmodule Prismatic.Orchestrator.PropertyTest do
  use ExUnit.Case
  use ExUnitProperties

  alias Prismatic.Orchestrator.{Session, Job, Artifact}

  property "session IDs are deterministic for identical inputs" do
    check all(
      request <- request_generator(),
      metadata <- metadata_generator(),
      context <- context_generator()
    ) do
      session1 = Session.new(request, metadata, context)
      session2 = Session.new(request, metadata, context)

      assert session1.id == session2.id
    end
  end

  property "job validation catches invalid states" do
    check all(job <- job_generator()) do
      case Job.validate(job) do
        :ok ->
          # Valid job should have consistent state
          if job.status == :completed do
            assert job.result != nil
          end

        {:error, _reason} ->
          # Invalid job should have inconsistency
          :ok
      end
    end
  end

  # Generators

  defp request_generator do
    fixed_map(%{
      type: member_of(["ir_analysis", "pvm_workflow"]),
      payload: map_of(atom(:alphanumeric), term()),
      context: map_of(atom(:alphanumeric), term())
    })
  end

  defp metadata_generator do
    fixed_map(%{
      priority: member_of([:low, :normal, :high, :urgent])
    })
  end

  defp context_generator do
    fixed_map(%{
      user: string(:alphanumeric, min_length: 1)
    })
  end

  defp job_generator do
    # Generate valid and invalid jobs
    gen all(
      status <- member_of([:pending, :running, :completed, :failed]),
      has_result <- boolean(),
      has_error <- boolean()
    ) do
      base_job = Job.new("session-123", 1, :ir_analysis, %{})

      base_job
      |> Map.put(:status, status)
      |> Map.put(:result, if(has_result, do: %{data: "result"}, else: nil))
      |> Map.put(:error, if(has_error, do: "error", else: nil))
    end
  end
end
```

### Performance Testing

Benchmark critical operations:

```elixir
defmodule Prismatic.Orchestrator.BenchmarkTest do
  use ExUnit.Case

  alias Prismatic.Orchestrator

  @tag :benchmark
  test "benchmark dispatch throughput" do
    request = %{
      type: "ir_analysis",
      payload: %{target: "example.com"},
      context: %{user: "benchmark"}
    }

    # Warm up
    Orchestrator.dispatch(request)

    # Benchmark
    {time_us, _result} = :timer.tc(fn ->
      Enum.each(1..100, fn _ ->
        Orchestrator.dispatch(request)
      end)
    end)

    avg_time_ms = time_us / 1000 / 100

    IO.puts("Average dispatch time: #{avg_time_ms}ms")

    # Assert performance SLA
    assert avg_time_ms < 100, "Dispatch too slow: #{avg_time_ms}ms"
  end
end
```

---

## Debugging Techniques

### Enable Debug Logging

```elixir
# config/dev.exs
config :logger, level: :debug

# Enable Orchestrator-specific debug logs
config :prismatic, :orchestrator,
  debug: true
```

### IEx Debugging

```elixir
# Start IEx with orchestrator
iex -S mix

# Load orchestrator modules
alias Prismatic.Orchestrator
alias Prismatic.Orchestrator.{Session, Job, Artifact, EventWriter, BlackboardCoordinator}

# Create test request
request = %{
  type: "ir_analysis",
  payload: %{target: "debug.example.com"},
  context: %{user: "debugger"}
}

# Step through execution
{:ok, result} = Orchestrator.dispatch(request)

# Inspect session
IO.inspect(result.session, label: "Session")

# Inspect jobs
Enum.each(result.jobs, fn job ->
  IO.inspect(job, label: "Job #{job.id}")
end)

# Inspect artifacts
Enum.each(result.artifacts, fn artifact ->
  IO.inspect(artifact, label: "Artifact #{artifact.id}")
end)

# Get event log
{:ok, events} = EventWriter.get_events(result.session.id)
Enum.each(events, fn event ->
  IO.inspect(event.metadata[:event_type], label: "Event")
end)

# Get Blackboard frames
{:ok, frames} = BlackboardCoordinator.get_frames(result.session.id)
{:ok, stats} = BlackboardCoordinator.get_frame_stats(result.session.id)
IO.inspect(stats, label: "Frame stats")
```

### Breakpoint Debugging

```elixir
# Add IEx.pry() to code
defp execute_job_by_type(%Job{type: :ir_execution} = job, state) do
  require IEx
  IEx.pry()  # Execution pauses here

  # ... rest of function
end

# Run with IEx
iex -S mix
```

### Trace Debugging

```elixir
# Trace function calls
:dbg.tracer()
:dbg.p(:all, :c)
:dbg.tpl(Prismatic.Orchestrator, :dispatch, :x)

# Make request
Orchestrator.dispatch(request)

# See trace output
```

### Event Log Analysis

```elixir
# Analyze event sequence for debugging
defmodule EventAnalyzer do
  def analyze_session(session_id) do
    {:ok, events} = EventWriter.get_events(session_id)

    events
    |> Enum.map(fn event ->
      %{
        seq: event.metadata[:seq],
        type: event.metadata[:event_type],
        timestamp: event.ts,
        data: event.metadata[:event_data]
      }
    end)
    |> Enum.each(&IO.inspect/1)
  end

  def find_slow_operations(session_id, threshold_ms \\ 1000) do
    {:ok, events} = EventWriter.get_events(session_id)

    events
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [start_event, end_event] ->
      duration_ms = DateTime.diff(end_event.ts, start_event.ts, :millisecond)
      duration_ms > threshold_ms
    end)
    |> Enum.map(fn [start_event, end_event] ->
      %{
        operation: start_event.metadata[:event_type],
        duration_ms: DateTime.diff(end_event.ts, start_event.ts, :millisecond)
      }
    end)
  end
end
```

---

## Code Contribution Guidelines

### Code Style

Follow Elixir community conventions:

```elixir
# Good: Clear function names, pattern matching
defp extract_session_id(%{session_id: session_id}), do: session_id
defp extract_session_id(session_id) when is_binary(session_id), do: session_id
defp extract_session_id(_), do: "unknown-session"

# Bad: Complex nested conditions
defp extract_session_id(context) do
  if is_map(context) do
    if Map.has_key?(context, :session_id) do
      context.session_id
    else
      "unknown-session"
    end
  else
    if is_binary(context) do
      context
    else
      "unknown-session"
    end
  end
end
```

### Documentation

**Always include**:
- `@moduledoc` for every module
- `@doc` for every public function
- `@spec` for every public function
- Examples in docs

```elixir
defmodule MyModule do
  @moduledoc """
  Brief description of module purpose.

  ## Features

  - Feature 1
  - Feature 2

  ## Usage

      iex> MyModule.do_something(%{})
      {:ok, result}
  """

  @doc """
  Does something useful.

  ## Parameters

    * `input` - Input description
    * `opts` - Options (keyword list)

  ## Options

    * `:option1` - Option 1 description (default: value)

  ## Returns

    * `{:ok, result}` on success
    * `{:error, reason}` on failure

  ## Examples

      iex> MyModule.do_something(%{key: "value"})
      {:ok, %{processed: true}}
  """
  @spec do_something(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def do_something(input, opts \\ []) do
    # Implementation
  end
end
```

### Testing Requirements

**Every contribution must include**:
- Unit tests for all new functions
- Integration tests for new features
- Property-based tests for complex logic (optional but encouraged)
- Test coverage > 80%

### Pull Request Checklist

- [ ] All tests pass (`mix test`)
- [ ] Zero compilation warnings (`mix compile --warnings-as-errors`)
- [ ] Credo passes (`mix credo --strict`)
- [ ] Documentation complete (`@moduledoc`, `@doc`, `@spec`)
- [ ] Examples in documentation
- [ ] CHANGELOG.md updated
- [ ] Quality debt eliminated (see CLAUDE.md)

---

## Performance Optimization

### Profiling

```elixir
# Profile with :fprof
:fprof.trace([:start, {:procs, Process.list()}])

# Run operation
Orchestrator.dispatch(request)

:fprof.trace(:stop)
:fprof.profile()
:fprof.analyse([:totals, {:sort, :own}])
```

### Optimization Techniques

**1. Reduce Event Log Writes**:

```elixir
# Batch event writes
defp write_events_batch(events) do
  EventWriter.write_events(events)  # Single write operation
end
```

**2. Optimize Blackboard Queries**:

```elixir
# Use specific frame type filters
{:ok, job_frames} = BlackboardCoordinator.get_frames(
  session_id,
  frame_type: :job_started,
  limit: 10
)
```

**3. Cache Frequently Accessed Data**:

```elixir
# Cache session metadata
defmodule SessionCache do
  use Agent

  def start_link(_) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  def get_session(session_id) do
    Agent.get(__MODULE__, fn cache ->
      Map.get(cache, session_id)
    end)
  end

  def put_session(session_id, session) do
    Agent.update(__MODULE__, fn cache ->
      Map.put(cache, session_id, session)
    end)
  end
end
```

---

**Last Updated**: 2025-11-26
**Maintainer**: Delta Squad (Documentation & Architecture)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
