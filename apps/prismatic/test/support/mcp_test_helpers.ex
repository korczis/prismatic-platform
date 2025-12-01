defmodule Prismatic.MCPTestHelpers do
  @moduledoc """
  MCP integration testing helpers for testing MCP-coordinated features
  without requiring a live MCP server.

  This module provides comprehensive mocking and testing utilities for:
  - MCP server response simulation
  - Blackboard operation testing
  - Circuit breaker state management
  - Health check mocking
  - Multi-agent coordination testing

  ## Features

  - Mock MCP tool responses (success/error)
  - Blackboard data assertions
  - Circuit breaker simulation
  - Health check stubbing
  - Agent coordination helpers

  ## Usage

      defmodule Prismatic.Investigations.RunCoordinatorTest do
        use Prismatic.DataCase
        import Prismatic.MCPTestHelpers

        setup do
          # Mock MCP server responses
          mock_mcp_success("blackboard.create", %{key: "test_run:123"})
          mock_mcp_success("blackboard.append", %{status: "success"})

          :ok
        end

        test "coordinator uses blackboard for state" do
          {:ok, run} = RunCoordinator.start_run("test-case-id")

          # Assert blackboard contains expected data
          assert_blackboard_contains("epistemic_run:\#{run.id}", %{
            status: :osint_collection
          })
        end

        test "handles MCP server failure gracefully" do
          # Simulate MCP down
          simulate_mcp_down(5000)

          # Circuit breaker should open
          assert_circuit_breaker_open?()

          # Operations should fail fast
          assert {:error, :circuit_open} = RunCoordinator.start_run("test-id")
        end
      end

  **Note**: All mocks are automatically cleaned up after each test via ExUnit callbacks.
  """

  import ExUnit.Assertions

  @doc """
  Mocks a successful MCP tool response.

  Stores the mock response in ETS for retrieval during tests.

  ## Examples

      mock_mcp_success("blackboard.create", %{key: "test_key", value: "test_value"})

      mock_mcp_success("compilation.status", %{
        warnings: [],
        errors: [],
        status: "success"
      })
  """
  def mock_mcp_success(tool, response_data \\ %{}) do
    # Store mock response in ETS
    ensure_mcp_mock_table()

    :ets.insert(
      :test_mcp_mocks,
      {tool,
       {:ok,
        %{
          "tool" => tool,
          "status" => "success",
          "data" => response_data,
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }}}
    )

    :ok
  end

  @doc """
  Mocks a failed MCP tool response.

  ## Examples

      mock_mcp_error("blackboard.get", :not_found)

      mock_mcp_error("compilation.check", "Compilation failed with 3 errors")
  """
  def mock_mcp_error(tool, error_reason) do
    # Store mock error in ETS
    ensure_mcp_mock_table()

    :ets.insert(
      :test_mcp_mocks,
      {tool,
       {:error,
        %{
          "tool" => tool,
          "status" => "error",
          "error" => error_reason,
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }}}
    )

    :ok
  end

  @doc """
  Retrieves a mocked MCP response.

  Used internally by test MCP client.

  ## Examples

      {:ok, response} = get_mocked_response("blackboard.create")
  """
  def get_mocked_response(tool) do
    case :ets.lookup(:test_mcp_mocks, tool) do
      [{^tool, response}] -> response
      [] -> {:error, :no_mock_configured}
    end
  end

  @doc """
  Asserts that the blackboard contains the expected key with matching value.

  ## Examples

      assert_blackboard_contains("epistemic_run:123", %{status: :completed})

      assert_blackboard_contains("test_key", "expected_value")
  """
  def assert_blackboard_contains(key, expected_value) do
    # Query the test blackboard (backed by ETS in test mode)
    case get_blackboard_value(key) do
      {:ok, actual_value} ->
        assert actual_value == expected_value,
               "Expected blackboard[#{key}] to be #{inspect(expected_value)}, got: #{inspect(actual_value)}"

      {:error, :not_found} ->
        flunk("Expected blackboard to contain key: #{key}")
    end

    :ok
  end

  @doc """
  Retrieves a value from the test blackboard.

  ## Examples

      {:ok, value} = get_blackboard_value("epistemic_run:123")
      {:error, :not_found} = get_blackboard_value("nonexistent_key")
  """
  def get_blackboard_value(key) do
    # Access test ETS table for blackboard
    case :ets.lookup(:test_blackboard, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Sets a value in the test blackboard.

  Useful for setting up test state before running operations.

  ## Examples

      set_blackboard_value("epistemic_run:123", %{
        status: :osint_collection,
        progress: 35
      })
  """
  def set_blackboard_value(key, value) do
    :ets.insert(:test_blackboard, {key, value})
    :ok
  end

  @doc """
  Clears all data from the test blackboard.

  Automatically called in test setup to ensure clean state.

  ## Examples

      clear_blackboard()
  """
  def clear_blackboard do
    case :ets.whereis(:test_blackboard) do
      :undefined ->
        # Create table if it doesn't exist
        :ets.new(:test_blackboard, [:set, :public, :named_table])

      _pid ->
        # Clear existing table
        :ets.delete_all_objects(:test_blackboard)
    end

    :ok
  end

  @doc """
  Simulates MCP server being down for a specified duration.

  Useful for testing circuit breaker behavior and error handling.

  ## Examples

      simulate_mcp_down(5000)  # Down for 5 seconds

      # Circuit breaker should open
      assert_circuit_breaker_open?()
  """
  def simulate_mcp_down(duration_ms \\ 5000) do
    # Store circuit breaker state
    set_circuit_breaker_state(:open)

    # Clear all mocks (will cause lookups to fail)
    ensure_mcp_mock_table()
    :ets.delete_all_objects(:test_mcp_mocks)

    # Schedule recovery
    Process.send_after(self(), :recover_mcp, duration_ms)

    :ok
  end

  @doc """
  Recovers MCP server from simulated downtime.

  Called automatically after simulate_mcp_down timeout, but can be called
  manually for testing recovery scenarios.

  ## Examples

      simulate_mcp_down(5000)
      # ... test failure handling ...

      recover_mcp()
      # ... test recovery behavior ...
  """
  def recover_mcp do
    set_circuit_breaker_state(:closed)

    # Restore successful mock responses
    mock_mcp_success("blackboard.create", %{})
    mock_mcp_success("blackboard.get", %{})
    mock_mcp_success("blackboard.append", %{})

    :ok
  end

  @doc """
  Sets the circuit breaker state for testing.

  ## States

  - `:closed` - Normal operation (default)
  - `:open` - Circuit breaker tripped, failing fast
  - `:half_open` - Testing recovery

  ## Examples

      set_circuit_breaker_state(:open)
      assert_circuit_breaker_open?()

      set_circuit_breaker_state(:half_open)
      assert_circuit_breaker_half_open?()
  """
  def set_circuit_breaker_state(state) when state in [:closed, :open, :half_open] do
    :ets.insert(:test_circuit_breaker, {:state, state})
    :ok
  end

  @doc """
  Gets the current circuit breaker state.

  ## Examples

      :closed = get_circuit_breaker_state()
  """
  def get_circuit_breaker_state do
    case :ets.lookup(:test_circuit_breaker, :state) do
      [{:state, state}] -> state
      [] -> :closed
    end
  end

  @doc """
  Asserts that the circuit breaker is in the open state.

  ## Examples

      simulate_mcp_down()
      assert_circuit_breaker_open?()
  """
  def assert_circuit_breaker_open? do
    state = get_circuit_breaker_state()

    assert state == :open,
           "Expected circuit breaker to be :open, got: #{inspect(state)}"

    true
  end

  @doc """
  Asserts that the circuit breaker is in the closed state.

  ## Examples

      assert_circuit_breaker_closed?()
  """
  def assert_circuit_breaker_closed? do
    state = get_circuit_breaker_state()

    assert state == :closed,
           "Expected circuit breaker to be :closed, got: #{inspect(state)}"

    true
  end

  @doc """
  Asserts that the circuit breaker is in the half-open state.

  ## Examples

      assert_circuit_breaker_half_open?()
  """
  def assert_circuit_breaker_half_open? do
    state = get_circuit_breaker_state()

    assert state == :half_open,
           "Expected circuit breaker to be :half_open, got: #{inspect(state)}"

    true
  end

  @doc """
  Mocks a health check response from MCP server.

  ## Examples

      mock_health_check(:healthy)
      mock_health_check(:degraded, %{cpu: 85, memory: 90})
      mock_health_check(:unhealthy, %{errors: ["Database connection lost"]})
  """
  def mock_health_check(status, details \\ %{})
      when status in [:healthy, :degraded, :unhealthy, :critical] do
    ensure_mcp_mock_table()

    :ets.insert(
      :test_mcp_mocks,
      {:health_check,
       {:ok,
        %{
          "status" => to_string(status),
          "details" => details,
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        }}}
    )

    :ok
  end

  @doc """
  Creates a mock blackboard context for testing.

  Sets up a complete blackboard environment with key, initial state,
  and mock responses.

  ## Examples

      context = create_mock_blackboard_context("epistemic_run:123", %{
        status: :pending,
        progress: 0
      })

      assert context.key == "epistemic_run:123"
  """
  def create_mock_blackboard_context(key, initial_state \\ %{}) do
    # Create blackboard entry
    set_blackboard_value(key, initial_state)

    # Mock successful operations
    mock_mcp_success("blackboard.create", %{key: key})
    mock_mcp_success("blackboard.get", initial_state)
    mock_mcp_success("blackboard.append", %{status: "success"})

    %{
      key: key,
      initial_state: initial_state,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Simulates a complete MCP agent workflow.

  Creates blackboard, runs agent, appends results, verifies state.

  ## Examples

      workflow = simulate_agent_workflow("osint-specialist", %{
        case_id: "test-123",
        identifier: "test@example.com"
      })

      assert workflow.status == :completed
  """
  def simulate_agent_workflow(agent_id, params) do
    run_id = "test_run_#{System.unique_integer([:positive])}"
    blackboard_key = "epistemic_run:#{run_id}"

    # Create blackboard
    create_mock_blackboard_context(blackboard_key, %{
      run_id: run_id,
      agent_id: agent_id,
      params: params,
      status: :running
    })

    # Simulate agent execution
    result = %{
      agent_id: agent_id,
      result_type: :osint_data,
      confidence_score: 0.85,
      data: %{
        collected_at: DateTime.utc_now() |> DateTime.truncate(:second),
        source: "test-source"
      }
    }

    # Append result to blackboard
    set_blackboard_value(blackboard_key, %{
      run_id: run_id,
      agent_id: agent_id,
      status: :completed,
      result: result
    })

    %{
      run_id: run_id,
      blackboard_key: blackboard_key,
      agent_id: agent_id,
      status: :completed,
      result: result
    }
  end

  @doc """
  Asserts that an agent workflow completed successfully.

  ## Examples

      workflow = simulate_agent_workflow("osint-specialist", params)
      assert_workflow_completed(workflow)
  """
  def assert_workflow_completed(workflow) do
    assert workflow.status == :completed,
           "Expected workflow to be completed, got: #{inspect(workflow.status)}"

    assert_blackboard_contains(workflow.blackboard_key, %{
      run_id: workflow.run_id,
      agent_id: workflow.agent_id,
      status: :completed,
      result: workflow.result
    })

    true
  end

  @doc """
  Sets up test environment with all necessary ETS tables and mocks.

  Call this in test setup or on_exit callbacks.

  ## Examples

      setup do
        setup_mcp_test_environment()
        on_exit(&teardown_mcp_test_environment/0)
        :ok
      end
  """
  def setup_mcp_test_environment do
    # Create test blackboard if needed
    unless :ets.whereis(:test_blackboard) != :undefined do
      :ets.new(:test_blackboard, [:set, :public, :named_table])
    end

    # Create circuit breaker state table if needed
    unless :ets.whereis(:test_circuit_breaker) != :undefined do
      :ets.new(:test_circuit_breaker, [:set, :public, :named_table])
    end

    # Clear tables
    clear_blackboard()
    set_circuit_breaker_state(:closed)

    # Set up default mocks
    mock_mcp_success("blackboard.create", %{})
    mock_mcp_success("blackboard.get", %{})
    mock_mcp_success("blackboard.append", %{})
    mock_health_check(:healthy)

    :ok
  end

  @doc """
  Tears down test environment and cleans up resources.

  ## Examples

      on_exit(&teardown_mcp_test_environment/0)
  """
  def teardown_mcp_test_environment do
    # Clear ETS tables
    clear_blackboard()

    # Reset circuit breaker
    set_circuit_breaker_state(:closed)

    # Clear MCP mocks
    if :ets.whereis(:test_mcp_mocks) != :undefined do
      :ets.delete_all_objects(:test_mcp_mocks)
    end

    :ok
  end

  # Private helper to ensure ETS table exists
  defp ensure_mcp_mock_table do
    unless :ets.whereis(:test_mcp_mocks) != :undefined do
      :ets.new(:test_mcp_mocks, [:set, :public, :named_table])
    end
  end
end
