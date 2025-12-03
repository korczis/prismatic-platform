defmodule PrismaticAgents.Capability.RouterTest do
  @moduledoc """
  Tests for the Capability Router - intelligent task routing.
  """

  use ExUnit.Case

  alias PrismaticAgents.Capability.Registry
  alias PrismaticAgents.Capability.Router

  setup do
    # Start fresh registry and router
    for process <- [Registry, Router] do
      case Process.whereis(process) do
        nil -> :ok
        _pid ->
          GenServer.stop(process, :normal)
          :timer.sleep(50)
      end
    end

    {:ok, _} = Registry.start_link([])
    {:ok, _} = Router.start_link([])

    on_exit(fn ->
      for process <- [Router, Registry] do
        if Process.whereis(process), do: GenServer.stop(process, :normal)
      end
    end)

    :ok
  end

  describe "route_task/1" do
    setup do
      # Register test agents
      Registry.register_agent("osint-fast", [
        %{
          domain: :osint,
          action: :extract_email,
          input_types: [:text, :html],
          confidence: 0.95,
          complexity: :simple
        }
      ])

      Registry.register_agent("osint-accurate", [
        %{
          domain: :osint,
          action: :extract_email,
          input_types: [:text],
          confidence: 0.99,
          complexity: :medium
        }
      ])

      Registry.register_agent("validator", [
        %{
          domain: :validation,
          action: :validate_email,
          input_types: [:email],
          confidence: 0.98
        }
      ])

      :ok
    end

    test "routes to best matching agent" do
      task = %{
        domain: :osint,
        action: :extract_email,
        input_type: :text
      }

      assert {:ok, agent_id} = Router.route_task(task)
      assert agent_id in ["osint-fast", "osint-accurate"]
    end

    test "returns error when no agent matches" do
      task = %{
        domain: :unknown,
        action: :unknown
      }

      assert {:error, :no_suitable_agent} = Router.route_task(task)
    end

    test "respects exclude_agents option" do
      task = %{
        domain: :osint,
        action: :extract_email,
        input_type: :text,
        exclude_agents: ["osint-fast"]
      }

      assert {:ok, agent_id} = Router.route_task(task)
      assert agent_id == "osint-accurate"
    end

    test "boosts preferred agents" do
      task = %{
        domain: :osint,
        action: :extract_email,
        input_type: :text,
        prefer_agents: ["osint-accurate"]
      }

      assert {:ok, agent_id} = Router.route_task(task)
      assert agent_id == "osint-accurate"
    end

    test "filters by input type" do
      task = %{
        domain: :osint,
        action: :extract_email,
        input_type: :html  # Only osint-fast supports HTML
      }

      assert {:ok, agent_id} = Router.route_task(task)
      assert agent_id == "osint-fast"
    end

    test "routes different domains to different agents" do
      osint_task = %{domain: :osint, action: :extract_email}
      validation_task = %{domain: :validation, action: :validate_email}

      assert {:ok, osint_agent} = Router.route_task(osint_task)
      assert {:ok, validation_agent} = Router.route_task(validation_task)

      assert osint_agent in ["osint-fast", "osint-accurate"]
      assert validation_agent == "validator"
    end
  end

  describe "score_agent_for_task/2" do
    setup do
      Registry.register_agent("scored-agent", [
        %{
          domain: :test,
          action: :test,
          input_types: [:text],
          confidence: 0.9
        }
      ])
      :ok
    end

    test "returns score for matching agent" do
      task = %{domain: :test, action: :test, input_type: :text}

      assert {:ok, score} = Router.score_agent_for_task("scored-agent", task)
      assert is_float(score)
      assert score > 0.0 and score <= 1.0
    end

    test "returns error for non-matching agent" do
      task = %{domain: :other, action: :other}

      assert {:error, :agent_not_suitable} = Router.score_agent_for_task("scored-agent", task)
    end
  end

  describe "get_routing_explanation/2" do
    setup do
      Registry.register_agent("explained-agent", [
        %{
          domain: :osint,
          action: :search,
          input_types: [:text],
          confidence: 0.95
        }
      ])
      :ok
    end

    test "returns detailed explanation" do
      task = %{domain: :osint, action: :search, input_type: :text}

      assert {:ok, explanation} = Router.get_routing_explanation("explained-agent", task)

      assert explanation.selected_agent == "explained-agent"
      assert is_binary(explanation.reason)
      assert is_map(explanation.score_breakdown)
      assert is_float(explanation.total_score)
      assert is_integer(explanation.routing_time_ms)
      assert is_integer(explanation.capabilities_matched)
    end

    test "returns error for unknown agent" do
      task = %{domain: :osint, action: :search}

      assert {:error, :agent_not_found} = Router.get_routing_explanation("unknown", task)
    end
  end

  describe "suggest_alternative_agents/3" do
    setup do
      # Register multiple agents with overlapping capabilities
      Registry.register_agent("primary-agent", [
        %{domain: :analysis, action: :score, input_types: [:text], confidence: 0.95}
      ])

      Registry.register_agent("backup-agent-1", [
        %{domain: :analysis, action: :score, input_types: [:text], confidence: 0.90}
      ])

      Registry.register_agent("backup-agent-2", [
        %{domain: :analysis, action: :score, input_types: [:text], confidence: 0.85}
      ])

      :ok
    end

    test "returns alternative agents excluding failed one" do
      task = %{domain: :analysis, action: :score, input_type: :text}

      alternatives = Router.suggest_alternative_agents("primary-agent", task)

      refute "primary-agent" in alternatives
      assert "backup-agent-1" in alternatives or "backup-agent-2" in alternatives
    end

    test "respects limit option" do
      task = %{domain: :analysis, action: :score, input_type: :text}

      alternatives = Router.suggest_alternative_agents("primary-agent", task, limit: 1)

      assert length(alternatives) == 1
    end

    test "returns empty list when no alternatives" do
      task = %{domain: :unique, action: :unique}

      alternatives = Router.suggest_alternative_agents("any-agent", task)

      assert alternatives == []
    end
  end

  describe "record_execution/4" do
    test "updates performance metrics" do
      Registry.register_agent("recording-agent", [
        %{domain: :test, action: :test}
      ])

      task = %{domain: :test, action: :test}

      :ok = Router.record_execution("recording-agent", task, true, 1500)

      {:ok, metrics} = Registry.get_performance_metrics("recording-agent")
      assert metrics.total_executions == 1
      assert metrics.successful_executions == 1
    end
  end

  describe "get_statistics/0" do
    test "returns routing statistics" do
      stats = Router.get_statistics()

      assert is_integer(stats.total_routes)
      assert is_integer(stats.successful_routes)
      assert is_integer(stats.failed_routes)
      assert is_float(stats.success_rate)
      assert is_integer(stats.avg_routing_time_ms)
      assert is_integer(stats.uptime_seconds)
    end

    test "tracks routing attempts" do
      Registry.register_agent("stats-agent", [
        %{domain: :stats, action: :test}
      ])

      # Make some routing attempts
      Router.route_task(%{domain: :stats, action: :test})
      Router.route_task(%{domain: :nonexistent, action: :test})

      stats = Router.get_statistics()

      assert stats.total_routes >= 2
      assert stats.successful_routes >= 1
      assert stats.failed_routes >= 1
    end
  end

  describe "urgency handling" do
    setup do
      # Register agents with different performance characteristics
      Registry.register_agent("fast-agent", [
        %{domain: :urgent, action: :process, input_types: [:text]}
      ])

      # Simulate fast agent with quick executions
      Registry.update_performance_metrics("fast-agent", true, 100)
      Registry.update_performance_metrics("fast-agent", true, 150)

      Registry.register_agent("slow-agent", [
        %{domain: :urgent, action: :process, input_types: [:text]}
      ])

      # Simulate slow agent
      Registry.update_performance_metrics("slow-agent", true, 5000)
      Registry.update_performance_metrics("slow-agent", true, 6000)

      :ok
    end

    test "critical urgency favors fast agents" do
      task = %{
        domain: :urgent,
        action: :process,
        input_type: :text,
        urgency: :critical
      }

      # Route multiple times to verify tendency
      results = for _ <- 1..5 do
        {:ok, agent_id} = Router.route_task(task)
        agent_id
      end

      # Fast agent should be selected more often for critical tasks
      fast_count = Enum.count(results, &(&1 == "fast-agent"))
      assert fast_count >= 3
    end
  end

  describe "complexity handling" do
    test "respects timeout based on complexity" do
      Registry.register_agent("complex-agent", [
        %{domain: :complex, action: :analyze, input_types: [:text]}
      ])

      # Simulate an agent that takes varying times
      # Complex tasks should allow for longer durations

      simple_task = %{domain: :complex, action: :analyze, complexity: :simple}
      complex_task = %{domain: :complex, action: :analyze, complexity: :intensive}

      {:ok, simple_agent} = Router.route_task(simple_task)
      {:ok, complex_agent} = Router.route_task(complex_task)

      # Both should route successfully
      assert simple_agent == "complex-agent"
      assert complex_agent == "complex-agent"
    end
  end
end
