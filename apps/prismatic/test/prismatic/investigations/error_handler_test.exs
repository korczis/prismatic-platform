defmodule Prismatic.Investigations.ErrorHandlerTest do
  @moduledoc """
  Tests for investigation error classification and the agent result cache.

  This file was a generated stub — a malformed module name
  (`...ErrorHandlertest`), a "# Add your tests here" placeholder, and a `doctest`
  line already commented out with the note "(broken: %{...} placeholder in @doc)".
  Someone had hit the uncompilable-doctest problem here before and worked around it
  by disabling the doctest rather than fixing the example, which left the file
  asserting nothing at all while still satisfying the missing-test ratchet.

  The cache tests below are the regression coverage for `init_result_cache/0`,
  which never created its ETS table: `:ets.whereis/1` answers `:undefined` for a
  missing table and `:undefined` is truthy, so the old `unless :ets.whereis(t)`
  guard never fired.
  """

  use ExUnit.Case, async: false

  @moduletag :unit

  alias Prismatic.Investigations.ErrorHandler

  @table :investigation_result_cache

  setup do
    # Start from a table that exists but is empty, so one test cannot see another's
    # entries. The table is :named_table and :public, so it outlives a single test.
    ErrorHandler.init_result_cache()
    :ets.delete_all_objects(@table)
    :ok
  end

  describe "init_result_cache/0" do
    test "actually creates the ETS table" do
      # REGRESSION: the guard was `unless :ets.whereis(@table)`, and :ets.whereis/1
      # returns the truthy atom :undefined when the table is absent, so :ets.new/2
      # was never reached and every later cache operation raised ArgumentError.
      :ets.delete(@table)
      assert :ets.whereis(@table) == :undefined

      ErrorHandler.init_result_cache()

      refute :ets.whereis(@table) == :undefined
    end

    test "is idempotent" do
      assert :ok = ErrorHandler.init_result_cache()
      assert :ok = ErrorHandler.init_result_cache()
    end
  end

  describe "set_cached_result/2 and cache fallback" do
    test "a cached agent result is returned as the fallback" do
      run_id = "run-#{System.unique_integer([:positive])}"
      agent_id = "agent-1"

      :ok = ErrorHandler.set_cached_result({run_id, agent_id}, %{answer: 42})

      # An :agent error that is neither a timeout nor a crash falls back to cache.
      assert {:fallback, {:ok, %{answer: 42}}} =
               ErrorHandler.handle_error(:agent, "unexpected failure", %{
                 run_id: run_id,
                 agent_id: agent_id
               })
    end

    test "a cache miss falls back to nil rather than raising" do
      assert {:fallback, nil} =
               ErrorHandler.handle_error(:agent, "unexpected failure", %{
                 run_id: "no-such-run",
                 agent_id: "no-such-agent"
               })
    end

    test "context without run_id/agent_id falls back to nil" do
      assert {:fallback, nil} = ErrorHandler.handle_error(:agent, "unexpected failure", %{})
    end
  end

  describe "clear_expired_cache/0" do
    test "keeps entries that are still inside the TTL" do
      run_id = "run-#{System.unique_integer([:positive])}"
      :ok = ErrorHandler.set_cached_result({run_id, "a"}, :fresh)

      assert :ok = ErrorHandler.clear_expired_cache()

      assert {:fallback, {:ok, :fresh}} =
               ErrorHandler.handle_error(:agent, "boom", %{run_id: run_id, agent_id: "a"})
    end

    test "drops entries older than the one-hour TTL" do
      run_id = "run-#{System.unique_integer([:positive])}"
      stale_timestamp = System.system_time(:millisecond) - :timer.hours(2)
      :ets.insert(@table, {{run_id, "a"}, {:stale, stale_timestamp}})

      assert :ok = ErrorHandler.clear_expired_cache()

      assert :ets.lookup(@table, {run_id, "a"}) == []
    end
  end

  describe "handle_error/3 classification" do
    test "validation errors fail fast" do
      assert {:fail_fast, _} = ErrorHandler.handle_error(:validation, "bad input", %{})
    end

    test "a retryable storage error asks for exponential backoff" do
      assert {:retry, :exponential_backoff} =
               ErrorHandler.handle_error(:storage, "connection refused", %{})
    end

    test "a non-retryable storage error fails fast" do
      assert {:fail_fast, message} = ErrorHandler.handle_error(:storage, "malformed row", %{})
      assert message =~ "Storage error"
    end

    test "an agent timeout asks for linear backoff" do
      assert {:retry, :linear_backoff} =
               ErrorHandler.handle_error(:agent, "timeout waiting for reply", %{})
    end

    test "a crashed agent is skipped" do
      assert {:skip, "Agent unavailable"} = ErrorHandler.handle_error(:agent, :noproc, %{})
    end

    test "mcp errors always retry" do
      assert {:retry, :exponential_backoff} = ErrorHandler.handle_error(:mcp, "anything", %{})
    end

    test "system errors fail fast" do
      assert {:fail_fast, message} = ErrorHandler.handle_error(:system, :enomem, %{})
      assert message =~ "System error"
    end
  end

  describe "format_error/1" do
    test "passes a binary through unchanged" do
      assert ErrorHandler.format_error("plain message") == "plain message"
    end

    test "names the component in a timeout" do
      assert ErrorHandler.format_error({:timeout, :storage}) =~ "storage"
    end

    test "unwraps an {:error, binary} tuple" do
      assert ErrorHandler.format_error({:error, "disk full"}) =~ "disk full"
    end

    test "renders an arbitrary term without raising" do
      assert is_binary(ErrorHandler.format_error(%{unexpected: :shape}))
    end
  end
end
