defmodule Prismatic.Blackboard.RuntimeTest do
  @moduledoc """
  Integration tests for the Blackboard Runtime system.

  Tests cover Knowledge Source execution, activation pipeline,
  resource management, error handling, and concurrent execution.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Blackboard.Agenda
  alias Prismatic.Blackboard.Runtime
  alias Prismatic.Blackboard.Store
  alias Prismatic.Blackboard.Types.Activation
  alias Prismatic.Blackboard.Types.Frame
  alias Test.Support.BlackboardGenerators

  @moduletag :integration
  @moduletag :runtime

  setup_all do
    Application.ensure_all_started(:prismatic)
    :ok
  end

  setup do
    # Start runtime with test configuration
    {:ok, runtime_pid} =
      Runtime.start_link(
        max_workers: 4,
        timeout_ms: 5000,
        max_queue_size: 100
      )

    # Start agenda system
    {:ok, agenda_pid} = Agenda.start_link([])

    # Register test Knowledge Sources
    register_test_knowledge_sources()

    on_exit(fn ->
      if Process.alive?(runtime_pid), do: GenServer.stop(runtime_pid)
      if Process.alive?(agenda_pid), do: GenServer.stop(agenda_pid)
    end)

    {:ok, runtime: runtime_pid, agenda: agenda_pid}
  end

  describe "Knowledge Source execution" do
    test "executes simple Knowledge Source successfully", %{runtime: runtime} do
      frame = create_test_frame("test-frame", :user_input, %{"text" => "Hello, world!"})

      # Create activation
      activation = %Activation{
        id: "test-activation",
        ks_id: :test_echo_ks,
        frame_id: frame.id,
        salience: 0.8,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Execute activation
      assert {:ok, result} = Runtime.execute_activation(runtime, activation, frame)

      # Verify result structure
      assert %{output_frames: output_frames, execution_time_ms: time} = result
      assert is_list(output_frames)
      assert is_number(time)
      assert time > 0
    end

    test "handles Knowledge Source timeout", %{runtime: runtime} do
      frame = create_test_frame("timeout-frame", :user_input, %{"text" => "slow request"})

      activation = %Activation{
        id: "timeout-activation",
        ks_id: :test_slow_ks,
        frame_id: frame.id,
        salience: 0.5,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Should timeout and return error
      assert {:error, :timeout} = Runtime.execute_activation(runtime, activation, frame)
    end

    test "handles Knowledge Source errors gracefully", %{runtime: runtime} do
      frame = create_test_frame("error-frame", :user_input, %{"text" => "cause error"})

      activation = %Activation{
        id: "error-activation",
        ks_id: :test_error_ks,
        frame_id: frame.id,
        salience: 0.3,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Should handle error and return structured error
      assert {:error, reason} = Runtime.execute_activation(runtime, activation, frame)
      assert is_binary(reason) or is_atom(reason)
    end

    property "executes various frame types correctly" do
      check all(frame <- BlackboardGenerators.frame()) do
        # Create activation for test KS that handles any frame type
        activation = %Activation{
          id: "prop-test-#{:rand.uniform(10_000)}",
          ks_id: :test_echo_ks,
          frame_id: frame.id,
          salience: 0.5,
          status: :pending,
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        case Runtime.execute_activation(self(), activation, frame) do
          {:ok, result} ->
            assert %{output_frames: _, execution_time_ms: _} = result

          {:error, _reason} ->
            # Errors are acceptable for some frame types
            :ok
        end
      end
    end
  end

  describe "concurrent execution" do
    test "handles multiple concurrent activations", %{runtime: runtime} do
      frames =
        for i <- 1..10 do
          create_test_frame("concurrent-#{i}", :user_input, %{"index" => i})
        end

      activations =
        for {frame, i} <- Enum.with_index(frames, 1) do
          %Activation{
            id: "concurrent-activation-#{i}",
            ks_id: :test_echo_ks,
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end

      # Execute all activations concurrently
      tasks =
        for {activation, frame} <- Enum.zip(activations, frames) do
          Task.async(fn ->
            Runtime.execute_activation(runtime, activation, frame)
          end)
        end

      # Wait for all results
      results = Task.await_many(tasks, 10_000)

      # Verify all executions completed (either success or handled error)
      assert length(results) == 10
      successful = Enum.count(results, &match?({:ok, _}, &1))
      failed = Enum.count(results, &match?({:error, _}, &1))

      assert successful + failed == 10
      # Most should succeed for simple echo KS
      assert successful >= 8
    end

    test "respects worker pool limits", %{runtime: runtime} do
      # Get current worker pool status
      assert %{available_workers: available, max_workers: max} = Runtime.get_worker_status(runtime)
      assert available <= max
      # From test configuration
      assert max == 4

      # Create more activations than workers
      activation_count = max * 2

      frames =
        for i <- 1..activation_count do
          create_test_frame("pool-test-#{i}", :user_input, %{"index" => i})
        end

      activations =
        for {frame, i} <- Enum.with_index(frames, 1) do
          %Activation{
            id: "pool-activation-#{i}",
            # Use slow KS to test queueing
            ks_id: :test_slow_ks,
            frame_id: frame.id,
            salience: 0.5,
            status: :pending,
            created_at: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end

      # Submit all activations (should queue some)
      start_time = System.monotonic_time(:millisecond)

      tasks =
        for {activation, frame} <- Enum.zip(activations, frames) do
          Task.async(fn ->
            Runtime.execute_activation(runtime, activation, frame)
          end)
        end

      # Check that worker pool is at capacity
      # Removed: # Removed: Process.sleep(100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination  # Let some activations start
      status = Runtime.get_worker_status(runtime)
      assert status.available_workers < status.max_workers

      # Wait for completion
      _results = Task.await_many(tasks, 30_000)
      total_time = System.monotonic_time(:millisecond) - start_time

      # Should take longer than single execution due to queueing
      # At least 1 second for multiple slow operations
      assert total_time > 1000
    end
  end

  describe "resource management" do
    test "tracks memory usage during execution", %{runtime: runtime} do
      frame = create_test_frame("memory-test", :user_input, %{"size" => "large"})

      activation = %Activation{
        id: "memory-activation",
        ks_id: :test_memory_ks,
        frame_id: frame.id,
        salience: 0.7,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Get initial memory
      initial_memory = :erlang.memory(:total)

      # Execute activation
      assert {:ok, result} = Runtime.execute_activation(runtime, activation, frame)

      # Verify memory tracking in result
      assert Map.has_key?(result, :memory_used_kb)
      assert is_number(result.memory_used_kb)
      assert result.memory_used_kb >= 0

      # Memory should be cleaned up after execution
      # Removed: # Removed: Process.sleep(100) - ARCHER SUPREME elimination - ARCHER SUPREME elimination  # Allow GC
      final_memory = :erlang.memory(:total)

      # Memory usage should be reasonable (allow for some variance)
      memory_growth = final_memory - initial_memory
      # Less than 10MB growth
      assert memory_growth < 10_000_000
    end

    test "enforces execution timeout", %{runtime: runtime} do
      frame = create_test_frame("timeout-test", :user_input, %{"delay" => 10_000})

      activation = %Activation{
        id: "timeout-enforcement",
        ks_id: :test_slow_ks,
        frame_id: frame.id,
        salience: 0.5,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Should timeout within configured limit (5000ms)
      start_time = System.monotonic_time(:millisecond)
      assert {:error, :timeout} = Runtime.execute_activation(runtime, activation, frame)
      execution_time = System.monotonic_time(:millisecond) - start_time

      # Should timeout around the configured timeout (5000ms)
      # At least close to timeout
      assert execution_time >= 4500
      # Not too much longer
      assert execution_time <= 6000
    end
  end

  describe "error recovery" do
    test "recovers from Knowledge Source crash", %{runtime: runtime} do
      frame = create_test_frame("crash-test", :user_input, %{"action" => "crash"})

      activation = %Activation{
        id: "crash-activation",
        ks_id: :test_crash_ks,
        frame_id: frame.id,
        salience: 0.4,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # KS should crash but runtime should handle it
      assert {:error, reason} = Runtime.execute_activation(runtime, activation, frame)
      assert reason in [:crashed, :error, "Knowledge Source crashed"]

      # Runtime should still be functional after crash
      good_frame = create_test_frame("post-crash", :user_input, %{"text" => "normal"})

      good_activation = %Activation{
        id: "post-crash-activation",
        ks_id: :test_echo_ks,
        frame_id: good_frame.id,
        salience: 0.8,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, _result} = Runtime.execute_activation(runtime, good_activation, good_frame)
    end

    test "handles invalid Knowledge Source gracefully", %{runtime: runtime} do
      frame = create_test_frame("invalid-ks-test", :user_input, %{"text" => "test"})

      activation = %Activation{
        id: "invalid-ks-activation",
        ks_id: :nonexistent_ks,
        frame_id: frame.id,
        salience: 0.5,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:error, :ks_not_found} = Runtime.execute_activation(runtime, activation, frame)
    end
  end

  describe "metrics and monitoring" do
    test "collects execution metrics", %{runtime: runtime} do
      frame = create_test_frame("metrics-test", :user_input, %{"text" => "measure me"})

      activation = %Activation{
        id: "metrics-activation",
        ks_id: :test_echo_ks,
        frame_id: frame.id,
        salience: 0.6,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Execute and collect metrics
      assert {:ok, result} = Runtime.execute_activation(runtime, activation, frame)

      # Verify metrics are present
      assert Map.has_key?(result, :execution_time_ms)
      assert Map.has_key?(result, :memory_used_kb)
      assert is_number(result.execution_time_ms)
      assert is_number(result.memory_used_kb)

      # Get runtime statistics
      stats = Runtime.get_statistics(runtime)
      assert Map.has_key?(stats, :total_executions)
      assert Map.has_key?(stats, :successful_executions)
      assert Map.has_key?(stats, :failed_executions)
      assert stats.total_executions >= 1
    end

    test "tracks performance over time", %{runtime: runtime} do
      # Execute multiple activations to build performance history
      frames =
        for i <- 1..5 do
          create_test_frame("perf-#{i}", :user_input, %{"index" => i})
        end

      for {frame, i} <- Enum.with_index(frames, 1) do
        activation = %Activation{
          id: "perf-activation-#{i}",
          ks_id: :test_echo_ks,
          frame_id: frame.id,
          salience: 0.5,
          status: :pending,
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        Runtime.execute_activation(runtime, activation, frame)
      end

      # Check performance metrics
      stats = Runtime.get_statistics(runtime)
      assert stats.total_executions >= 5
      assert Map.has_key?(stats, :avg_execution_time_ms)
      assert Map.has_key?(stats, :p95_execution_time_ms)
    end
  end

  ## Test Knowledge Sources

  defp register_test_knowledge_sources do
    # Register various test Knowledge Sources
    Runtime.register_ks(:test_echo_ks, TestEchoKS, %{enabled: true})
    Runtime.register_ks(:test_slow_ks, TestSlowKS, %{enabled: true})
    Runtime.register_ks(:test_error_ks, TestErrorKS, %{enabled: true})
    Runtime.register_ks(:test_crash_ks, TestCrashKS, %{enabled: true})
    Runtime.register_ks(:test_memory_ks, TestMemoryKS, %{enabled: true})
  end

  ## Helper Functions

  defp create_test_frame(id, type, slots) do
    %Frame{
      id: id,
      type: type,
      level: :raw,
      slots: slots,
      tags: [:test],
      meta: Prismatic.Blackboard.Types.Meta.new("test"),
      provenance: Prismatic.Blackboard.Types.Provenance.new()
    }
  end
end

# Mock Knowledge Sources for testing

defmodule TestEchoKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :user_input"]

  def salience(_frame), do: 0.5

  def execute(frame) do
    output_frame = %Prismatic.Blackboard.Types.Frame{
      id: "echo-#{frame.id}",
      type: :echo_response,
      level: :features,
      slots: %{"echo" => frame.slots, "processed_at" => DateTime.truncate(DateTime.utc_now(), :second)},
      tags: [:echo, :response],
      meta: Prismatic.Blackboard.Types.Meta.new("test_echo_ks"),
      provenance: Prismatic.Blackboard.Types.Provenance.new()
    }

    {:ok, [output_frame]}
  end
end

defmodule TestSlowKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :user_input"]

  def salience(_frame), do: 0.3

  def execute(frame) do
    # Simulate slow processing
    # Default 6 second delay (will timeout)
    delay = Map.get(frame.slots, "delay", 6000)
    Process.sleep(delay)

    {:ok, []}
  end
end

defmodule TestErrorKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :user_input"]

  def salience(_frame), do: 0.2

  def execute(frame) do
    if Map.get(frame.slots, "text") == "cause error" do
      {:error, "Intentional test error"}
    else
      {:ok, []}
    end
  end
end

defmodule TestCrashKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :user_input"]

  def salience(_frame), do: 0.1

  def execute(frame) do
    if Map.get(frame.slots, "action") == "crash" do
      raise "Intentional crash for testing"
    else
      {:ok, []}
    end
  end
end

defmodule TestMemoryKS do
  @moduledoc false
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def preconditions, do: ["type: :user_input"]

  def salience(_frame), do: 0.4

  def execute(frame) do
    # Allocate some memory for testing
    size = Map.get(frame.slots, "size", "small")

    _data =
      case size do
        "large" ->
          # Allocate ~1MB of data
          for _ <- 1..100_000, do: :rand.uniform()

        _ ->
          []
      end

    # Simulate some processing time
    {:ok, []}
  end
end
