defmodule PrismaticClaude.AutoHealing.RecoveryProtocolsTest do
  @moduledoc """
  Test suite for PrismaticClaude.AutoHealing.RecoveryProtocols.

  Most `recover_*` protocols in this module are designed as safety nets: they
  must survive the target service (Postgres, Redis, Meilisearch, Oban,
  Phoenix.PubSub, the MCP Exec.Server, ...) being unreachable or unconfigured
  without crashing the healing engine. In this test environment those
  external services are not guaranteed to be running, so most assertions
  here check the *contract* that `execute/2` always returns a well-formed
  `{:ok, recovery_result}` envelope (never raises, never returns a bare
  `{:error, _}` at the top level) regardless of whether the underlying
  dependency is up or down.

  Tests that assert a specific *success* outcome for a live dependency are
  tagged `@tag :integration` and are excluded from the default `mix test`
  run (see `mix.exs` `check.ci` / `.aiad/quality/test/mix.exs` `test.fast`
  aliases, which pass `--exclude integration`).
  """

  use ExUnit.Case, async: false

  alias PrismaticClaude.AutoHealing.RecoveryProtocols

  describe "list_protocols/0" do
    test "returns the full, stable list of supported components" do
      protocols = RecoveryProtocols.list_protocols()

      assert is_list(protocols)

      assert protocols == [
               :database,
               :redis,
               :meilisearch,
               :mcp_server,
               :blackboard,
               :oban,
               :phoenix_pubsub,
               :ets,
               :memory,
               :network,
               :cache,
               :process
             ]
    end
  end

  describe "recoverable?/1" do
    test "returns true for every component returned by list_protocols/0" do
      for component <- RecoveryProtocols.list_protocols() do
        assert RecoveryProtocols.recoverable?(component) == true
      end
    end

    test "returns false for a component with no recovery protocol" do
      refute RecoveryProtocols.recoverable?(:not_a_real_component)
      refute RecoveryProtocols.recoverable?(:filesystem)
    end
  end

  describe "get_success_rate/1" do
    test "always returns {:ok, rate} with rate as a float between 0.0 and 1.0" do
      # get_success_rate/1 has no {:error, _} return path: whether the
      # `healing_attempts` query succeeds, the table doesn't exist, or the
      # repo raises, every branch (including the rescue clause) normalizes
      # to {:ok, float}. This holds whether or not Postgres is reachable.
      for component <- [:database, :redis, :meilisearch, :unknown_component_xyz] do
        assert {:ok, rate} = RecoveryProtocols.get_success_rate(component)
        assert is_float(rate)
        assert rate >= 0.0 and rate <= 1.0
      end
    end
  end

  describe "register_protocol/2" do
    test "stores a custom protocol function in ETS and returns :ok" do
      protocol_fn = fn opts -> {:ok, %{actions_taken: ["custom recovery action"], opts: opts}} end

      assert :ok = RecoveryProtocols.register_protocol(:test_custom_component, protocol_fn)

      assert [{:test_custom_component, stored_fn}] =
               :ets.lookup(:custom_recovery_protocols, :test_custom_component)

      assert is_function(stored_fn, 1)
      assert stored_fn.(some: :opt) == {:ok, %{actions_taken: ["custom recovery action"], opts: [some: :opt]}}
    end

    test "overwrites a previously registered protocol for the same component" do
      first_fn = fn _opts -> {:ok, %{actions_taken: ["first"]}} end
      second_fn = fn _opts -> {:ok, %{actions_taken: ["second"]}} end

      assert :ok = RecoveryProtocols.register_protocol(:test_overwrite_component, first_fn)
      assert :ok = RecoveryProtocols.register_protocol(:test_overwrite_component, second_fn)

      assert [{:test_overwrite_component, stored_fn}] =
               :ets.lookup(:custom_recovery_protocols, :test_overwrite_component)

      assert stored_fn.([]) == {:ok, %{actions_taken: ["second"]}}
    end

    test "requires a 1-arity function (guard clause)" do
      assert_raise FunctionClauseError, fn ->
        RecoveryProtocols.register_protocol(:bad_arity_component, fn -> :ok end)
      end
    end
  end

  describe "execute/2 — protocols with no external dependency (always succeed)" do
    test "recovers :process without crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:process, terminate_stuck: false, max_attempts: 1)
      assert result.status == :success
      assert result.component == :process
      assert result.protocol == :process
      assert is_list(result.actions_taken)
      assert result.actions_taken != []
    end

    test "recovers :network without crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:network, max_attempts: 1)
      assert result.status == :success
      assert result.component == :network
    end

    test "recovers :memory without crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:memory, max_attempts: 1)
      assert result.status == :success
      assert result.component == :memory
    end

    test "recovers :ets without crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:ets, max_attempts: 1)
      assert result.status == :success
      assert result.component == :ets
    end

    test "recovers :cache without crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:cache, max_attempts: 1)
      assert result.status == :success
      assert result.component == :cache
    end
  end

  describe "execute/2 — optional dependencies (graceful whether configured or not)" do
    test "recovers :redis without crashing regardless of configuration" do
      assert {:ok, result} = RecoveryProtocols.execute(:redis, max_attempts: 1)
      assert result.status == :success
      assert result.component == :redis
    end

    test "recovers :oban without crashing regardless of whether it is running" do
      assert {:ok, result} = RecoveryProtocols.execute(:oban, max_attempts: 1)
      assert result.status == :success
      assert result.component == :oban
    end

    test "recovers :phoenix_pubsub without crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:phoenix_pubsub, max_attempts: 1)
      assert result.status == :success
      assert result.component == :phoenix_pubsub
    end

    test "recovers :blackboard without crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:blackboard, max_attempts: 1)
      assert result.status == :success
      assert result.component == :blackboard
    end
  end

  describe "execute/2 — services that may or may not be reachable in this environment" do
    test "recovers :database gracefully whether or not Postgres is reachable" do
      assert {:ok, result} = RecoveryProtocols.execute(:database, max_attempts: 1)
      assert result.component == :database
      assert result.status in [:success, :failed]
      assert is_list(result.actions_taken)
    end

    test "recovers :meilisearch gracefully whether or not the service is reachable" do
      assert {:ok, result} = RecoveryProtocols.execute(:meilisearch, max_attempts: 1)
      assert result.component == :meilisearch
      assert result.status in [:success, :failed]
    end

    @tag :integration
    test "successfully completes the full :database recovery when Postgres is reachable" do
      assert {:ok, result} = RecoveryProtocols.execute(:database, max_attempts: 1)
      assert result.status == :success
      assert result.metadata.connectivity_verified == true
      assert result.metadata.health_query_passed == true
    end

    @tag :integration
    test "successfully completes the full :meilisearch recovery when the service is reachable" do
      assert {:ok, result} = RecoveryProtocols.execute(:meilisearch, max_attempts: 1)
      assert result.status == :success
      assert result.metadata.meilisearch_healthy == true
    end
  end

  describe "execute/2 — deterministic stub failure" do
    test "recovers :mcp_server by returning a graceful :failed status (tool verification stub)" do
      # verify_tool_availability/0 is currently a stub that always returns
      # {:error, :tools_module_unavailable}; recover_mcp_server therefore
      # always fails, but execute/2 still wraps it as a well-formed,
      # non-crashing {:ok, %{status: :failed, ...}} envelope.
      assert {:ok, result} = RecoveryProtocols.execute(:mcp_server, max_attempts: 1)
      assert result.status == :failed
      assert result.component == :mcp_server
      assert {:tool_check_failed, :tools_module_unavailable} = result.metadata.error
    end
  end

  describe "execute/2 — unknown component" do
    test "returns a graceful :failed status instead of crashing" do
      assert {:ok, result} = RecoveryProtocols.execute(:totally_unknown_component, max_attempts: 1)
      assert result.status == :failed
      assert result.component == :totally_unknown_component
      assert result.metadata.error == :unknown_protocol
    end
  end

  describe "execute/2 — result envelope contract" do
    test "always returns a recovery_result map with the documented keys" do
      assert {:ok, result} = RecoveryProtocols.execute(:process, terminate_stuck: false, max_attempts: 1)

      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :component)
      assert Map.has_key?(result, :protocol)
      assert Map.has_key?(result, :attempts)
      assert Map.has_key?(result, :duration_ms)
      assert Map.has_key?(result, :actions_taken)
      assert Map.has_key?(result, :metadata)
      assert result.attempts == 1
      assert is_integer(result.duration_ms)
      assert result.duration_ms >= 0
    end
  end
end
