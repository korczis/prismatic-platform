defmodule Prismatic.E2ECase do
  @moduledoc """
  Base test case for end-to-end (E2E) integration tests.

  This module provides the essential setup for comprehensive E2E testing of the
  Prismatic platform, including database transactions, async support, and
  test utilities for complex scenarios involving multiple domains.

  ## Features

  - Database sandbox for isolated testing
  - Async test support with proper isolation
  - Helper functions for E2E test scenarios
  - Integration with ExUnit for comprehensive assertions
  - Support for multi-domain testing (Investigations + MCP + LiveView)

  ## Usage

      defmodule MyApp.E2E.SomeFeatureTest do
        use Prismatic.E2ECase, async: false

        describe "complex E2E workflow" do
          test "executes complete user journey" do
            # Test implementation
          end
        end
      end

  **Note**: E2E tests typically use `async: false` due to shared resources
  and complex state dependencies across multiple domains.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      alias Prismatic.Investigations
      alias Prismatic.Repo

      import Ecto
      import Ecto.Changeset
      import Ecto.Query
      import Prismatic.DataCase
      import Prismatic.E2ECase
    end
  end

  setup tags do
    Prismatic.DataCase.setup_sandbox(tags)
    :ok
  end

  @doc """
  Setup helper for tests tagged with `:async`.

  Sets up the database sandbox for tests that can run concurrently.
  """
  def setup_sandbox(tags) do
    pid =
      Ecto.Adapters.SQL.Sandbox.start_owner!(Prismatic.Repo,
        shared: not Map.get(tags, :async, false)
      )

    on_exit(fn -> Ecto.Adapters.SQL.Sandbox.stop_owner(pid) end)
  end

  @doc """
  A helper that transforms changeset errors into a map of messages.

      assert {:error, changeset} = Accounts.create_user(%{password: "short"})
      assert "password is too short" in errors_on(changeset).password
      assert %{password: ["password is too short"]} = errors_on(changeset)

  """
  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end

  @doc """
  Creates a test investigation case for E2E testing.

  ## Examples

      iex> case = create_test_case()
      iex> case.identifier
      "test-case@example.com"
      iex> case.identifier_type
      :email

  """
  def create_test_case(attrs \\ %{}) do
    default_attrs = %{
      identifier: "test-case-#{System.unique_integer([:positive])}@example.com",
      identifier_type: :email,
      priority: :normal,
      tags: ["test", "e2e"],
      metadata: %{
        created_for_test: true,
        test_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    attrs = Map.merge(default_attrs, attrs)

    case Prismatic.Investigations.create_case(attrs) do
      {:ok, case} ->
        case

      {:error, changeset} ->
        raise "Failed to create test case: #{inspect(errors_on(changeset))}"
    end
  end

  @doc """
  Creates a test epistemic run for E2E testing.

  ## Examples

      iex> case = create_test_case()
      iex> run = create_test_run(case)
      iex> run.status
      :pending

  """
  def create_test_run(test_case, _attrs \\ %{}) do
    # Note: start_epistemic_run/1 only takes the case record
    # Additional attrs would need to be handled separately
    case Prismatic.Investigations.start_epistemic_run(test_case) do
      {:ok, run} ->
        run

      {:error, reason} ->
        raise "Failed to create test run: #{inspect(reason)}"
    end
  end

  @doc """
  Creates a test IR result for E2E testing.

  ## Examples

      iex> run = create_test_run(case)
      iex> result = create_test_ir_result(run, %{agent_id: "osint-specialist"})
      iex> result.agent_id
      "osint-specialist"

  """
  def create_test_ir_result(run, attrs \\ %{}) do
    default_attrs = %{
      run_id: run.id,
      agent_id: "test-agent-#{System.unique_integer([:positive])}",
      result_type: :osint_data,
      osint_data: %{
        test_data: true,
        source: "test-source",
        collected_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          |> DateTime.to_iso8601()
      },
      confidence_score: 0.85,
      metadata: %{
        test_generated: true
      }
    }

    attrs = Map.merge(default_attrs, attrs)

    case Prismatic.Investigations.create_ir_result(attrs) do
      {:ok, result} ->
        result

      {:error, changeset} ->
        raise "Failed to create test IR result: #{inspect(errors_on(changeset))}"
    end
  end

  @doc """
  Waits for a condition to be met within a timeout.

  Useful for testing real-time updates and asynchronous processes.

  ## Examples

      # Wait for run status to change
      wait_for(fn ->
        run = Investigations.get_run!(run.id)
        run.status == :completed
      end, timeout: 5_000)

  """
  def wait_for(condition_fn, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 1_000)
    interval = Keyword.get(opts, :interval, 10)

    wait_for_with_timeout(condition_fn, timeout, interval)
  end

  defp wait_for_with_timeout(condition_fn, timeout, interval) when timeout > 0 do
    if condition_fn.() do
      :ok
    else
      :timer.sleep(interval)
      wait_for_with_timeout(condition_fn, timeout - interval, interval)
    end
  end

  defp wait_for_with_timeout(_condition_fn, timeout, _interval) when timeout <= 0 do
    raise "Timeout waiting for condition"
  end

  @doc """
  Asserts that a PubSub message is received within timeout.

  ## Examples

      # Subscribe to topic first
      run_id = "some-run-id"
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "epistemic_run:\#{run_id}")

      # Perform action that should trigger broadcast
      # Investigations.update_run_progress(run, :osint_collection, 50, %{})

      # Assert message received
      assert_receive_pubsub({:progress_update, %{completion_pct: 50}})

  """
  def assert_receive_pubsub(expected_message, timeout \\ 1_000) do
    assert_receive ^expected_message, timeout
  end

  @doc """
  Simulates MCP server response for testing.

  Useful when testing MCP integration without requiring actual MCP server.

  ## Examples

      response = simulate_mcp_response("blackboard.create", %{status: "success"})
      assert response.status == "success"

  """
  def simulate_mcp_response(tool_name, response_data \\ %{}) do
    %{
      tool: tool_name,
      status: "success",
      data: response_data,
      timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        |> DateTime.to_iso8601(),
      test_mode: true
    }
  end

  @doc """
  Measures execution time of a function.

  Useful for performance assertions in E2E tests.

  ## Examples

      {time_ms, result} = measure_time(fn ->
        Investigations.start_epistemic_run(case)
      end)

      assert time_ms < 100  # Should complete in under 100ms

  """
  def measure_time(fun) when is_function(fun, 0) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    end_time = System.monotonic_time(:millisecond)
    {end_time - start_time, result}
  end

  @doc """
  Captures log output during test execution.

  Useful for testing logging behavior and error handling.

  ## Examples

      logs = capture_log(fn ->
        Investigations.fail_run(run, "Test failure")
      end)

      assert logs =~ "Run failed"

  """
  def capture_log(fun) when is_function(fun, 0) do
    ExUnit.CaptureLog.capture_log(fun)
  end

  @doc """
  Flushes all mailbox messages.

  Useful for cleaning up between test assertions.

  ## Examples

      flush_mailbox()
      # Now mailbox is empty for next test

  """
  def flush_mailbox do
    receive do
      _ -> flush_mailbox()
    after
      0 -> :ok
    end
  end

  @doc """
  Creates a complete test scenario with case, run, and multiple IR results.

  ## Examples

      scenario = create_test_scenario(%{
        case_attrs: %{identifier: "special@test.com"},
        ir_count: 3
      })

      assert length(scenario.ir_results) == 3

  """
  def create_test_scenario(opts \\ %{}) do
    case_attrs = Map.get(opts, :case_attrs, %{})
    run_attrs = Map.get(opts, :run_attrs, %{})
    ir_count = Map.get(opts, :ir_count, 2)

    case = create_test_case(case_attrs)
    run = create_test_run(case, run_attrs)

    ir_results =
      for i <- 1..ir_count do
        create_test_ir_result(run, %{
          agent_id: "test-agent-#{i}",
          result_type: if(rem(i, 2) == 0, do: :analysis, else: :osint_data)
        })
      end

    %{
      case: case,
      run: run,
      ir_results: ir_results
    }
  end
end
