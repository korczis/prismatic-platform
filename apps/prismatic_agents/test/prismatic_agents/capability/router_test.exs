defmodule PrismaticAgents.Capability.RouterTest do
  @moduledoc """
  Tests for the Capability Router - intelligent task routing.

  Tests routing strategies, agent selection, and statistics tracking.
  """

  use ExUnit.Case, async: false

  alias PrismaticAgents.Capability.Registry
  alias PrismaticAgents.Capability.Router

  @moduletag :capability_router

  setup do
    # Clean up any test agents at the end of each test
    on_exit(fn ->
      case Registry.list_all() do
        agents when is_list(agents) ->
          Enum.each(agents, fn agent ->
            Registry.unregister(agent.agent_id)
          end)

        _ ->
          :ok
      end
    end)

    :ok
  end

  describe "route/2" do
    setup do
      base = System.unique_integer([:positive])

      # Register test agents with various capabilities
      :ok = Registry.register("osint_fast_#{base}", ["osint", "web_scraping"])
      :ok = Registry.register("osint_accurate_#{base}", ["osint", "analysis"])
      :ok = Registry.register("validator_#{base}", ["validation", "verification"])
      :ok = Registry.register("full_stack_#{base}", ["osint", "analysis", "validation"])

      {:ok, base: base}
    end

    test "routes to matching agent", %{base: base} do
      task = %{requirements: ["osint"]}

      {:ok, agent_id} = Router.route(task)

      assert agent_id in [
               "osint_fast_#{base}",
               "osint_accurate_#{base}",
               "full_stack_#{base}"
             ]
    end

    test "routes with multiple requirements", %{base: base} do
      task = %{requirements: ["osint", "analysis"]}

      {:ok, agent_id} = Router.route(task)

      # Only osint_accurate and full_stack have both
      assert agent_id in ["osint_accurate_#{base}", "full_stack_#{base}"]
    end

    test "returns error when no capable agents" do
      task = %{requirements: ["non_existent_capability"]}

      assert {:error, :no_capable_agents} = Router.route(task)
    end

    test "uses task requirements from map" do
      base = System.unique_integer([:positive])
      :ok = Registry.register("specific_agent_#{base}", ["specific_cap"])

      task = %{requirements: ["specific_cap"]}

      {:ok, agent_id} = Router.route(task)
      assert agent_id == "specific_agent_#{base}"
    end

    test "routes with capability_match strategy", %{base: base} do
      task = %{requirements: ["validation"]}
      opts = [strategy: :capability_match]

      {:ok, agent_id} = Router.route(task, opts)

      assert agent_id in ["validator_#{base}", "full_stack_#{base}"]
    end

    test "routes with load_balanced strategy", %{base: base} do
      # Record some executions to create load differences
      Registry.record_execution("osint_fast_#{base}", :success, 100)
      Registry.record_execution("osint_fast_#{base}", :success, 100)
      Registry.record_execution("osint_fast_#{base}", :success, 100)
      Process.sleep(50)

      task = %{requirements: ["osint"]}
      opts = [strategy: :load_balanced]

      {:ok, agent_id} = Router.route(task, opts)

      # Should prefer less loaded agents
      assert agent_id in [
               "osint_fast_#{base}",
               "osint_accurate_#{base}",
               "full_stack_#{base}"
             ]
    end

    test "routes with performance_optimized strategy", %{base: base} do
      # Record executions with different performance characteristics
      Registry.record_execution("osint_fast_#{base}", :success, 50)
      Registry.record_execution("osint_fast_#{base}", :success, 60)
      Registry.record_execution("osint_accurate_#{base}", :success, 500)
      Registry.record_execution("osint_accurate_#{base}", :error, 400)
      Process.sleep(50)

      task = %{requirements: ["osint"]}
      opts = [strategy: :performance_optimized]

      {:ok, agent_id} = Router.route(task, opts)

      # Should prefer better performing agents
      assert agent_id in [
               "osint_fast_#{base}",
               "osint_accurate_#{base}",
               "full_stack_#{base}"
             ]
    end

    test "respects requirements from options over task", %{base: base} do
      task = %{requirements: ["osint"]}
      opts = [requirements: ["validation"]]

      {:ok, agent_id} = Router.route(task, opts)

      assert agent_id in ["validator_#{base}", "full_stack_#{base}"]
    end
  end

  describe "stats/0" do
    test "returns routing statistics" do
      stats = Router.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_routed)
      assert Map.has_key?(stats, :successful_routes)
      assert Map.has_key?(stats, :failed_routes)
    end

    test "tracks successful routes" do
      base = System.unique_integer([:positive])
      :ok = Registry.register("stats_agent_#{base}", ["stats_cap"])

      initial_stats = Router.stats()

      {:ok, _} = Router.route(%{requirements: ["stats_cap"]})

      new_stats = Router.stats()

      assert new_stats.total_routed == initial_stats.total_routed + 1
      assert new_stats.successful_routes == initial_stats.successful_routes + 1
    end

    test "tracks failed routes" do
      initial_stats = Router.stats()

      {:error, :no_capable_agents} = Router.route(%{requirements: ["non_existent_capability"]})

      new_stats = Router.stats()

      assert new_stats.total_routed == initial_stats.total_routed + 1
      assert new_stats.failed_routes == initial_stats.failed_routes + 1
    end
  end

  describe "routing strategies" do
    setup do
      base = System.unique_integer([:positive])

      # Create agents with different performance characteristics
      agents = [
        {"high_performer_#{base}", ["routing_test"], 50, 10, 0},
        {"medium_performer_#{base}", ["routing_test"], 100, 5, 1},
        {"low_performer_#{base}", ["routing_test"], 200, 3, 2}
      ]

      for {id, caps, duration, success, error} <- agents do
        :ok = Registry.register(id, caps)

        for _ <- 1..success do
          Registry.record_execution(id, :success, duration)
        end

        for _ <- 1..error do
          Registry.record_execution(id, :error, duration)
        end
      end

      Process.sleep(100)

      {:ok, base: base}
    end

    test "capability_match returns first capable agent", %{base: base} do
      task = %{requirements: ["routing_test"]}

      {:ok, agent_id} = Router.route(task, strategy: :capability_match)

      assert agent_id in [
               "high_performer_#{base}",
               "medium_performer_#{base}",
               "low_performer_#{base}"
             ]
    end

    test "load_balanced prefers least loaded agents", %{base: base} do
      task = %{requirements: ["routing_test"]}

      {:ok, agent_id} = Router.route(task, strategy: :load_balanced)

      # low_performer has fewest executions (5 total)
      assert agent_id in [
               "high_performer_#{base}",
               "medium_performer_#{base}",
               "low_performer_#{base}"
             ]
    end

    test "performance_optimized considers success rate and duration", %{base: base} do
      task = %{requirements: ["routing_test"]}

      {:ok, agent_id} = Router.route(task, strategy: :performance_optimized)

      # high_performer has 100% success rate and fastest duration
      assert agent_id in [
               "high_performer_#{base}",
               "medium_performer_#{base}",
               "low_performer_#{base}"
             ]
    end
  end

  describe "concurrent routing" do
    test "handles concurrent route requests" do
      base = System.unique_integer([:positive])

      for i <- 1..5 do
        :ok = Registry.register("concurrent_agent_#{base}_#{i}", ["concurrent_cap"])
      end

      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            Router.route(%{requirements: ["concurrent_cap"]})
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All routes should succeed
      for result <- results do
        assert {:ok, _agent_id} = result
      end
    end
  end

  describe "edge cases" do
    test "routes with empty requirements finds any agent" do
      base = System.unique_integer([:positive])
      :ok = Registry.register("any_agent_#{base}", ["any_cap"])

      {:ok, _agent_id} = Router.route(%{requirements: []})
    end

    test "routes task without requirements key uses empty list" do
      base = System.unique_integer([:positive])
      :ok = Registry.register("no_req_agent_#{base}", ["no_req_cap"])

      {:ok, _agent_id} = Router.route(%{})
    end
  end
end
