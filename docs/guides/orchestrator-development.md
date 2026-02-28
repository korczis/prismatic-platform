# Orchestrator Development Guide

**Version**: 1.0.0
**Last Updated**: 2025-11-26
**Status**: Production Ready

---

## Table of Contents

1. [Setup](#setup)
2. [Development Workflow](#development-workflow)
3. [Testing Guidelines](#testing-guidelines)
4. [Debugging Tips](#debugging-tips)
5. [Adding New Features](#adding-new-features)
6. [Code Style](#code-style)
7. [Common Patterns](#common-patterns)
8. [Troubleshooting](#troubleshooting)

---

## Setup

### Prerequisites

- **Elixir**: 1.19+ (with OTP 27+)
- **PostgreSQL**: 14+ (for Ecto integration)
- **Rust**: 1.75+ (for IR.Engine)
- **Git**: For version control

### Initial Setup

```bash
# Clone repository
git clone https://github.com/your-org/prismatic-platform.git
cd prismatic-platform

# Install dependencies
mix deps.get
mix deps.compile

# Initialize database
mix ecto.create
mix ecto.migrate

# Initialize ETS tables (Sequencer)
iex -S mix
iex> Prismatic.Orchestrator.Sequencer.init()
:ok

# Run tests
mix test apps/prismatic/test/prismatic/orchestrator

# Start Phoenix server
mix phx.server
```

### Directory Structure

```
apps/prismatic/
├── lib/
│   ├── prismatic/
│   │   ├── orchestrator.ex                    # Main entry point
│   │   └── orchestrator/
│   │       ├── session.ex                     # Session management
│   │       ├── job.ex                         # Job execution
│   │       ├── artifact.ex                    # Artifact generation
│   │       ├── sequencer.ex                   # Sequence generation
│   │       ├── event_writer.ex                # Event sourcing
│   │       ├── snapshot_manager.ex            # State snapshots
│   │       ├── blackboard_frames.ex           # Real-time coordination
│   │       ├── telemetry_broadcaster.ex       # Metrics broadcasting
│   │       ├── error_handler.ex               # Error handling
│   │       ├── ir_executor.ex                 # IR orchestration
│   │       └── pvm_executor.ex                # PVM orchestration
│   ├── ir/
│   │   └── engine.ex                          # IR Engine (7-stage)
│   └── pvm.ex                                 # PVM (6 workflow steps)
│
├── test/
│   └── prismatic/
│       └── orchestrator/
│           ├── session_test.exs               # Session tests
│           ├── job_test.exs                   # Job tests
│           ├── artifact_test.exs              # Artifact tests
│           ├── event_writer_test.exs          # Event sourcing tests
│           ├── blackboard_frames_test.exs     # Blackboard tests
│           ├── integration_test.exs           # E2E tests
│           └── ...
│
└── storage/orchestrator/
    ├── events/                                # JSONL event logs
    │   └── {session_id}.jsonl
    └── snapshots/                             # Compressed snapshots
        └── {session_id}/
            └── snapshot_{seq}.etf
```

---

## Development Workflow

### 1. Create Feature Branch

```bash
git checkout -b feature/orchestrator-new-feature
```

### 2. Write Tests First (TDD)

```elixir
# test/prismatic/orchestrator/my_feature_test.exs
defmodule Prismatic.Orchestrator.MyFeatureTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.MyFeature

  describe "new_function/1" do
    test "returns expected result" do
      input = %{key: "value"}
      assert {:ok, result} = MyFeature.new_function(input)
      assert result.key == "value"
    end

    test "handles invalid input" do
      assert {:error, :invalid_input} = MyFeature.new_function(%{})
    end
  end
end
```

### 3. Implement Feature

```elixir
# lib/prismatic/orchestrator/my_feature.ex
defmodule Prismatic.Orchestrator.MyFeature do
  @moduledoc """
  Description of the feature.

  ## Examples

      iex> MyFeature.new_function(%{key: "value"})
      {:ok, %{key: "value"}}

  """

  @doc """
  Process input and return result.

  ## Parameters

    * `input` - Input map with required keys

  ## Returns

    * `{:ok, result}` on success
    * `{:error, reason}` on failure

  """
  @spec new_function(map()) :: {:ok, map()} | {:error, term()}
  def new_function(input) when is_map(input) do
    case validate_input(input) do
      :ok -> {:ok, process_input(input)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_input(input) do
    if Map.has_key?(input, :key), do: :ok, else: {:error, :invalid_input}
  end

  defp process_input(input) do
    input
  end
end
```

### 4. Run Tests

```bash
# Run specific test file
mix test test/prismatic/orchestrator/my_feature_test.exs

# Run all orchestrator tests
mix test apps/prismatic/test/prismatic/orchestrator

# Run with coverage
mix test --cover

# Run with verbose output
mix test --trace
```

### 5. Format and Lint

```bash
# Format code
mix format

# Run Credo (static analysis)
mix credo --strict

# Run Dialyzer (type checking)
mix dialyzer
```

### 6. Commit Changes

```bash
git add .
git commit -m "feat(orchestrator): add new feature for X

Implemented new_function/1 to handle Y use case.
Added comprehensive tests with 100% coverage.

Closes #123"
```

### 7. Create Pull Request

```bash
git push origin feature/orchestrator-new-feature

# Create PR on GitHub/GitLab
# Ensure CI passes before merging
```

---

## Testing Guidelines

### Test Organization

```elixir
defmodule Prismatic.Orchestrator.MyModuleTest do
  use ExUnit.Case, async: true  # Enable parallel execution

  # Test setup
  setup do
    # Clean up before each test
    Sequencer.reset()
    :ok
  end

  # Group related tests
  describe "function_name/1" do
    test "handles valid input" do
      # Arrange
      input = %{key: "value"}

      # Act
      result = MyModule.function_name(input)

      # Assert
      assert {:ok, output} = result
      assert output.key == "value"
    end

    test "handles invalid input" do
      assert {:error, :invalid} = MyModule.function_name(%{})
    end

    test "handles edge cases" do
      # Test nil, empty, large inputs, etc.
    end
  end
end
```

### Property-Based Testing

```elixir
defmodule Prismatic.Orchestrator.SequencerPropertyTest do
  use ExUnit.Case
  use PropCheck

  property "sequence numbers are monotonic" do
    forall session_id <- utf8() do
      seq1 = Sequencer.next_job(session_id)
      seq2 = Sequencer.next_job(session_id)
      seq2 > seq1
    end
  end

  property "checksums are deterministic" do
    forall data <- map(atom(), any()) do
      checksum1 = Artifact.calculate_checksum(data)
      checksum2 = Artifact.calculate_checksum(data)
      checksum1 == checksum2
    end
  end
end
```

### Integration Testing

```elixir
defmodule Prismatic.Orchestrator.IntegrationTest do
  use ExUnit.Case

  describe "complete orchestration workflow" do
    test "IR analysis request processes successfully" do
      # Given
      request = %{
        type: "ir_analysis",
        payload: %{target: "example.com"},
        context: %{user: "test"}
      }

      # When
      {:ok, result} = Orchestrator.dispatch(request)

      # Then
      assert result.session.status == :completed
      assert length(result.jobs) == 3
      assert length(result.artifacts) >= 1

      # Verify event log
      event_count = EventWriter.get_event_count(result.session.id)
      assert event_count > 0

      # Verify blackboard frames
      {:ok, frames} = BlackboardFrames.get_session_frames(result.session.id)
      assert length(frames) > 0
    end
  end
end
```

### Test Coverage Requirements

- **Unit Tests**: 100% coverage for business logic
- **Integration Tests**: All main workflows
- **Property Tests**: Deterministic properties (sequences, checksums)
- **Edge Cases**: Nil, empty, large inputs

---

## Debugging Tips

### 1. IEx Debugging

```elixir
# Start IEx with mix
iex -S mix

# Load and test module
iex> request = %{type: "ir_analysis", payload: %{target: "example.com"}, context: %{user: "test"}}
iex> {:ok, result} = Orchestrator.dispatch(request)

# Inspect session
iex> result.session
%Session{id: "...", status: :completed, ...}

# Check event count
iex> EventWriter.get_event_count(result.session.id)
25

# Get blackboard frames
iex> {:ok, frames} = BlackboardFrames.get_session_frames(result.session.id)
iex> Enum.each(frames, &IO.inspect/1)
```

### 2. Logger Configuration

```elixir
# config/dev.exs
config :logger, level: :debug

# In code
require Logger

Logger.debug("Session created: #{session.id}")
Logger.info("Job completed: #{job.id}")
Logger.warning("Retry attempt #{attempt} failed")
Logger.error("Orchestration failed: #{inspect(error)}")
```

### 3. Observer Tool

```elixir
# Start Observer
iex> :observer.start()

# View:
# - Processes (sorted by memory, reductions)
# - System Info (memory, CPU, I/O)
# - ETS tables (orchestrator_sequences, blackboard)
```

### 4. Telemetry Debugging

```elixir
# Attach telemetry handler
:telemetry.attach(
  "orchestrator-debug",
  [:prismatic, :orchestrator, :dispatch, :stop],
  fn event_name, measurements, metadata, _config ->
    IO.inspect({event_name, measurements, metadata})
  end,
  nil
)

# Execute operation
Orchestrator.dispatch(request)

# See telemetry output
```

### 5. Tracing with :sys

```elixir
# Trace GenServer calls
:sys.trace(EventWriter, true)

# Execute operations
EventWriter.write_event(:session_started, session_id, %{})

# See trace output:
# *DBG* EventWriter got call {:write_event, :session_started, ...}
# *DBG* EventWriter replied :ok to ...
```

---

## Adding New Features

### Adding New Job Type

```elixir
# 1. Define job type atom
# In job.ex, add to @type job_type
@type job_type ::
  :data_collection
  | :ir_execution
  | :pvm_execution
  | :my_new_job_type  # <- Add here

# 2. Add job planning logic
# In orchestrator.ex
defp plan_my_new_jobs(session, request) do
  [
    create_job(session.id, 1, :my_new_job_type, request.payload)
  ]
end

# 3. Add job execution handler
defp execute_job_by_type(%Job{type: :my_new_job_type} = job, state) do
  Logger.info("Executing my new job type for job #{job.id}")

  # Execute custom logic
  result = MyNewExecutor.execute(job.payload, state)

  # Create artifact
  artifact = create_artifact(job.session_id, job.id, 1, :my_new_result, result)

  {result, [artifact]}
end

# 4. Add request type routing
defp plan_execution(session, %{type: "my_new_type"} = request) do
  plan_my_new_jobs(session, request)
end

# 5. Write tests
test "my_new_job_type executes successfully" do
  # Test implementation
end
```

### Adding New Event Type

```elixir
# 1. Define event type
# In blackboard_frames.ex
@type event_type ::
  :session_started
  | :job_started
  | :my_new_event  # <- Add here

# 2. Add event writing
EventWriter.write_event(:my_new_event, session_id, %{
  custom_data: "value"
})

# 3. Add blackboard frame creation
BlackboardFrames.create_session_frame(session, :my_new_event, %{
  custom_data: "value"
})

# 4. Write tests
test "my_new_event is written and broadcasted" do
  # Test implementation
end
```

---

## Code Style

### Documentation

```elixir
defmodule MyModule do
  @moduledoc """
  One-line description.

  Detailed explanation with examples.

  ## Examples

      iex> MyModule.function(input)
      {:ok, result}

  """

  @doc """
  Function description.

  ## Parameters

    * `param1` - Description
    * `param2` - Description

  ## Returns

    * `{:ok, result}` - Success case
    * `{:error, reason}` - Error case

  ## Examples

      iex> function(param1, param2)
      {:ok, result}

  """
  @spec function(term(), term()) :: {:ok, term()} | {:error, term()}
  def function(param1, param2) do
    # Implementation
  end
end
```

### Naming Conventions

- **Modules**: `PascalCase` (e.g., `Orchestrator`, `EventWriter`)
- **Functions**: `snake_case` (e.g., `dispatch/1`, `write_event/3`)
- **Variables**: `snake_case` (e.g., `session_id`, `event_count`)
- **Atoms**: `snake_case` (e.g., `:session_started`, `:ir_execution`)
- **Constants**: `@screaming_snake_case` (e.g., `@max_retries`)

### Error Handling

```elixir
# Use with clause for sequential operations
def process_request(request) do
  with {:ok, validated} <- validate(request),
       {:ok, session} <- create_session(validated),
       {:ok, result} <- execute(session) do
    {:ok, result}
  else
    {:error, :validation_failed} = error ->
      Logger.error("Validation failed: #{inspect(error)}")
      error

    {:error, reason} = error ->
      Logger.error("Unexpected error: #{inspect(reason)}")
      error
  end
end

# Use case for pattern matching
def handle_result(result) do
  case result do
    {:ok, value} -> process_value(value)
    {:error, :not_found} -> default_value()
    {:error, reason} -> raise "Unexpected error: #{inspect(reason)}"
  end
end
```

---

## Common Patterns

### Pattern 1: Event Sourcing

```elixir
# Write event
EventWriter.write_event(:session_started, session_id, %{
  metadata: session.metadata,
  context: session.context
})

# Create blackboard frame (automatic)
# BlackboardFrames.put_frame() called internally by EventWriter

# Snapshot creation (periodic)
if EventWriter.get_event_count(session_id) % 25 == 0 do
  SnapshotManager.create_snapshot(session_id, state, seq)
end
```

### Pattern 2: Job Execution Pipeline

```elixir
def execute_jobs_pipeline(state) do
  state.jobs
  |> Enum.reduce(state, &execute_single_job/2)
end

defp execute_single_job(job, state) do
  started_job = %{job | status: :running, started_at: DateTime.utc_now()}

  try do
    {result, artifacts} = execute_job_by_type(started_job, state)

    completed_job = %{started_job |
      status: :completed,
      completed_at: DateTime.utc_now(),
      result: result
    }

    %{state |
      completed_jobs: state.completed_jobs ++ [completed_job],
      artifacts: state.artifacts ++ artifacts
    }
  rescue
    error ->
      failed_job = %{started_job | status: :failed, error: error}
      %{state | completed_jobs: state.completed_jobs ++ [failed_job]}
  end
end
```

### Pattern 3: Deterministic Sequencing

```elixir
# Initialize ETS tables once
Sequencer.init()

# Get next sequence (thread-safe)
session_seq = Sequencer.next_session()
job_seq = Sequencer.next_job(session_id)
artifact_seq = Sequencer.next_artifact(job_id)

# Query current sequence (without incrementing)
current = Sequencer.current_session()
```

---

## Troubleshooting

### Tests Failing

**Problem**: Tests fail intermittently

**Diagnosis**:
```elixir
# Check if tests are using shared state
# Bad: async: true with shared ETS tables
use ExUnit.Case, async: true  # Don't use with shared state

# Good: Reset state before each test
setup do
  Sequencer.reset()
  :ok
end
```

**Solution**: Use `async: false` or implement proper test isolation

### Event Log Corruption

**Problem**: JSONL file contains invalid JSON

**Diagnosis**:
```bash
# Validate JSONL file
jq . storage/orchestrator/events/{session_id}.jsonl

# Find invalid lines
grep -n '{' storage/orchestrator/events/{session_id}.jsonl | grep -v '}'
```

**Solution**: Implement atomic writes with temporary files:
```elixir
# Write to temp file first
temp_path = "#{path}.tmp"
File.write!(temp_path, data)

# Atomic rename
File.rename!(temp_path, path)
```

### Memory Leak

**Problem**: Memory usage grows unbounded

**Diagnosis**:
```elixir
# Check ETS table sizes
:ets.info(:orchestrator_sequences, :size)
:ets.info(:prismatic_kernel_blackboard, :size)

# Check process memory
:recon.proc_count(:memory, 10)

# Check for process leaks
length(Process.list())
```

**Solution**: Implement session cleanup and timeouts

---

## Related Documentation

- **[Main Orchestrator Documentation](../../apps/prismatic/ORCHESTRATOR.md)** - Complete reference
- **[Architecture Diagrams](../architecture/orchestrator-architecture.md)** - Visual system overview
- **[API Documentation](../api/orchestrator-api.md)** - API reference
- **[Performance Guide](../architecture/orchestrator-performance.md)** - Performance tuning

---

**Maintained by**: Prismatic Platform Team
**Last Updated**: 2025-11-26
**Status**: Production Ready ✅

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
