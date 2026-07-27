defmodule Prismatic.MCP.Integration.ThreeNLBridgeTest do
  @moduledoc """
  Tests for `Prismatic.MCP.Integration.ThreeNLBridge`, the GenServer bridge
  connecting the MCP Daemon with the 3NL subsystem.

  `ThreeNLBridge` registers itself under its own module name
  (`GenServer.start_link(__MODULE__, opts, name: __MODULE__)`), so it is a
  process-wide singleton. This module is intentionally `async: false`: an
  existing `async: true` suite
  (`apps/prismatic_mcp/test/integration/three_nl_bridge_integration_test.exs`)
  also starts/stops the same named process, and ExUnit only guarantees that
  non-async ("sync") cases run after every async case has finished — running
  this suite async as well would race both files for the same registered
  name.

  Two real behaviors under test:

  1. `subscribe/0` and `unsubscribe/0` wrap `Phoenix.PubSub` calls against
     `Prismatic.PubSub`, which `Prismatic.MCP.Application` starts as part of
     its own supervision tree — so the real success path is exercised here
     without needing to fake anything.
  2. `get_status/1`, `analyze/3`, `healing_decision/2`, `evolution_decision/2`,
     `health/0`, `check_health_now/0`, and `fusion_stats/0` all wrap
     `GenServer.call/3`. When the target process isn't registered,
     `GenServer.call/3` terminates the caller via `exit/1` — not `raise/1` —
     so the module's `rescue` clauses around those calls do NOT actually
     catch that failure mode (the module's own `# ZERO:RESCUE_OK` comments
     say as much: they're kept broad "in case a future raise-based failure
     mode is introduced," not because they catch `:noproc` today). The
     "bridge not running" tests below use `catch_exit/1` to document this
     real, current behavior rather than asserting a `{:error, _}` return
     that would never actually happen.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.Integration.ThreeNLBridge

  setup do
    on_exit(fn ->
      case Process.whereis(ThreeNLBridge) do
        nil ->
          :ok

        pid ->
          # Stop-then-check-alive is inherently racy under heavy scheduler
          # contention (shared CI/dev boxes running many concurrent test
          # suites): the process can terminate on its own (or via a prior
          # teardown) between the lookup above and this call. Swallow the
          # resulting :noproc exit — by teardown time the test body has
          # already run and asserted; a process that's already gone needs
          # no further cleanup.
          try do
            GenServer.stop(pid, :normal, 5_000)
          catch
            :exit, _ -> :ok
          end
      end
    end)

    :ok
  end

  describe "start_link/1" do
    test "starts the bridge and registers it under its module name" do
      assert {:ok, pid} = ThreeNLBridge.start_link([])
      assert Process.alive?(pid)
      assert Process.whereis(ThreeNLBridge) == pid
    end

    test "accepts health_check_interval and auto_initialize options" do
      assert {:ok, pid} =
               ThreeNLBridge.start_link(health_check_interval: 60_000, auto_initialize: false)

      assert Process.alive?(pid)
    end

    test "accepts fallback_enabled option" do
      assert {:ok, pid} = ThreeNLBridge.start_link(fallback_enabled: false)
      assert Process.alive?(pid)
    end
  end

  describe "subscribe/0 and unsubscribe/0 (real Prismatic.PubSub)" do
    test "subscribe/0 registers the caller on the bridge PubSub topic" do
      assert :ok = ThreeNLBridge.subscribe()
    end

    test "unsubscribe/0 is safe even without a prior subscribe/0" do
      assert :ok = ThreeNLBridge.unsubscribe()
    end

    test "subscribe/0 then unsubscribe/0 round-trips cleanly" do
      assert :ok = ThreeNLBridge.subscribe()
      assert :ok = ThreeNLBridge.unsubscribe()
    end

    test "subscribe/0 can be called multiple times without error" do
      assert :ok = ThreeNLBridge.subscribe()
      assert :ok = ThreeNLBridge.subscribe()
      assert :ok = ThreeNLBridge.unsubscribe()
    end
  end

  describe "get_status/1, health/0, check_health_now/0, fusion_stats/0 (bridge running)" do
    setup do
      {:ok, pid} = ThreeNLBridge.start_link([])
      %{pid: pid}
    end

    test "get_status/1 returns bridge metadata merged with 3NL layer status", %{pid: pid} do
      assert {:ok, status} = ThreeNLBridge.get_status()
      assert Process.alive?(pid)
      assert is_map(status)
      assert Map.has_key?(status, "bridge")

      bridge_info = status["bridge"]
      assert Map.has_key?(bridge_info, "initialized_at")
      assert Map.has_key?(bridge_info, "fusion_stats")
    end

    test "get_status/1 accepts verbose and include_agents options" do
      assert {:ok, _status} = ThreeNLBridge.get_status(verbose: true, include_agents: false)
    end

    test "health/0 reports overall health derived from layer availability" do
      assert {:ok, health} = ThreeNLBridge.health()
      assert health.overall in [:healthy, :degraded, :unhealthy]
      assert is_map(health.layers)
      assert health.available_count <= health.total_count
      assert is_map(health.fusion_stats)
    end

    test "check_health_now/0 forces a fresh check and stamps checked_at" do
      assert {:ok, health} = ThreeNLBridge.check_health_now()
      assert %DateTime{} = health.checked_at
      assert health.overall in [:healthy, :degraded, :unhealthy]
    end

    test "fusion_stats/0 starts at zero before any fusion analysis" do
      assert {:ok, stats} = ThreeNLBridge.fusion_stats()
      assert stats.total_fusions == 0
      assert stats.successful_fusions == 0
      assert stats.failed_fusions == 0
      assert stats.avg_duration_ms == 0
    end
  end

  describe "analyze/3, healing_decision/2, evolution_decision/2 (bridge running)" do
    setup do
      {:ok, _pid} = ThreeNLBridge.start_link([])
      :ok
    end

    test "analyze/3 defaults to :fusion analysis and returns an ok/error tuple" do
      result = ThreeNLBridge.analyze("test input for default fusion analysis")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "analyze/3 accepts :l1, :l2, :l3, and :fusion analysis types" do
      for type <- [:l1, :l2, :l3, :fusion] do
        result = ThreeNLBridge.analyze("input for #{type}", type)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end

      assert ThreeNLBridge |> Process.whereis() |> Process.alive?()
    end

    test "analyze/3 accepts custom context and fusion weights" do
      result =
        ThreeNLBridge.analyze("weighted input", :fusion,
          weights: %{"l1" => 0.5, "l2" => 0.3, "l3" => 0.2},
          context: %{"case_id" => "tach-test"}
        )

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "healing_decision/2 returns an ok/error tuple for a described issue" do
      result =
        ThreeNLBridge.healing_decision("compile error in module",
          issue_type: "compilation",
          severity: "high"
        )

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "evolution_decision/2 returns an ok/error tuple for a described opportunity" do
      result =
        ThreeNLBridge.evolution_decision("optimize database query performance",
          opportunity_type: "optimization",
          priority: "high"
        )

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "a successful fusion analysis increments fusion_stats/0 totals" do
      {:ok, stats_before} = ThreeNLBridge.fusion_stats()

      ThreeNLBridge.analyze("stats tracking input", :fusion)

      {:ok, stats_after} = ThreeNLBridge.fusion_stats()
      assert stats_after.total_fusions == stats_before.total_fusions + 1
    end
  end

  describe "initialize_layer/1 (bridge running)" do
    setup do
      {:ok, _pid} = ThreeNLBridge.start_link([])
      :ok
    end

    test "initialize_layer/1 returns :ok or a structured error for each known layer" do
      for layer <- [:l1_logic, :l2_neural, :l3_linguistic, :coordinator] do
        result = ThreeNLBridge.initialize_layer(layer)
        assert result == :ok or match?({:error, _}, result)
      end
    end
  end

  describe "client functions exit (not rescue) when the bridge is not running" do
    test "get_status/1 exits instead of returning {:error, _} when unregistered" do
      assert Process.whereis(ThreeNLBridge) == nil
      assert catch_exit(ThreeNLBridge.get_status())
    end

    test "analyze/3 exits instead of returning {:error, _} when unregistered" do
      assert Process.whereis(ThreeNLBridge) == nil
      assert catch_exit(ThreeNLBridge.analyze("test", :fusion))
    end

    test "healing_decision/2 exits instead of returning {:error, _} when unregistered" do
      assert Process.whereis(ThreeNLBridge) == nil
      assert catch_exit(ThreeNLBridge.healing_decision("issue"))
    end

    test "evolution_decision/2 exits instead of returning {:error, _} when unregistered" do
      assert Process.whereis(ThreeNLBridge) == nil
      assert catch_exit(ThreeNLBridge.evolution_decision("opportunity"))
    end

    test "health/0 exits instead of returning {:error, _} when unregistered" do
      assert Process.whereis(ThreeNLBridge) == nil
      assert catch_exit(ThreeNLBridge.health())
    end

    test "check_health_now/0 exits instead of returning {:error, _} when unregistered" do
      assert Process.whereis(ThreeNLBridge) == nil
      assert catch_exit(ThreeNLBridge.check_health_now())
    end

    test "fusion_stats/0 exits instead of returning {:error, _} when unregistered" do
      assert Process.whereis(ThreeNLBridge) == nil
      assert catch_exit(ThreeNLBridge.fusion_stats())
    end
  end
end
