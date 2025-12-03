defmodule PrismaticAgents.Capability.RegistryTest do
  @moduledoc """
  Tests for the Capability Registry - agent discovery and performance tracking.
  """

  use ExUnit.Case

  alias PrismaticAgents.Capability.Registry

  setup do
    # Start a fresh registry for each test
    # We need to handle the case where it's already running
    case Process.whereis(Registry) do
      nil ->
        {:ok, _pid} = Registry.start_link([])
      _pid ->
        # Stop existing and restart
        GenServer.stop(Registry, :normal)
        :timer.sleep(50)
        {:ok, _pid} = Registry.start_link([])
    end

    on_exit(fn ->
      if Process.whereis(Registry) do
        GenServer.stop(Registry, :normal)
      end
    end)

    :ok
  end

  describe "register_agent/2" do
    test "registers agent with valid capabilities" do
      capabilities = [
        %{domain: :osint, action: :extract_email, input_types: [:text]},
        %{domain: :validation, action: :validate_email, input_types: [:email]}
      ]

      assert :ok = Registry.register_agent("email-specialist", capabilities)
    end

    test "returns error for empty capabilities" do
      assert {:error, :no_valid_capabilities} = Registry.register_agent("empty-agent", [])
    end

    test "filters invalid capabilities" do
      capabilities = [
        %{domain: :osint, action: :extract},  # Valid
        %{invalid: true},                      # Invalid - no domain/action
        %{domain: :analysis, action: :score}   # Valid
      ]

      assert :ok = Registry.register_agent("mixed-agent", capabilities)

      {:ok, caps} = Registry.get_agent_capabilities("mixed-agent")
      assert length(caps) == 2
    end

    test "handles atom agent IDs" do
      capabilities = [%{domain: :test, action: :test}]
      assert :ok = Registry.register_agent(:atom_agent, capabilities)

      {:ok, caps} = Registry.get_agent_capabilities("atom_agent")
      assert length(caps) == 1
    end
  end

  describe "unregister_agent/1" do
    test "removes agent and capabilities" do
      capabilities = [%{domain: :test, action: :test}]
      :ok = Registry.register_agent("temp-agent", capabilities)

      assert :ok = Registry.unregister_agent("temp-agent")
      assert {:error, :not_found} = Registry.get_agent_capabilities("temp-agent")
    end

    test "handles non-existent agent" do
      assert :ok = Registry.unregister_agent("non-existent")
    end
  end

  describe "find_agents_for_task/4" do
    setup do
      # Register test agents
      Registry.register_agent("osint-1", [
        %{domain: :osint, action: :extract_email, input_types: [:text, :html], confidence: 0.95}
      ])

      Registry.register_agent("osint-2", [
        %{domain: :osint, action: :extract_email, input_types: [:text], confidence: 0.85}
      ])

      Registry.register_agent("validator", [
        %{domain: :validation, action: :validate_email, input_types: [:email]}
      ])

      :ok
    end

    test "finds agents by domain and action" do
      agents = Registry.find_agents_for_task(:osint, :extract_email, :any)

      assert length(agents) == 2
      agent_ids = Enum.map(agents, & &1.agent_id)
      assert "osint-1" in agent_ids
      assert "osint-2" in agent_ids
    end

    test "filters by input type" do
      agents = Registry.find_agents_for_task(:osint, :extract_email, :html)

      # Only osint-1 supports :html input
      assert length(agents) == 1
      assert hd(agents).agent_id == "osint-1"
    end

    test "respects min_confidence option" do
      agents = Registry.find_agents_for_task(:osint, :extract_email, :text, min_confidence: 0.90)

      # Only osint-1 has confidence >= 0.90
      assert length(agents) == 1
      assert hd(agents).agent_id == "osint-1"
    end

    test "respects limit option" do
      agents = Registry.find_agents_for_task(:osint, :extract_email, :text, limit: 1)

      assert length(agents) == 1
    end

    test "returns empty list when no matches" do
      agents = Registry.find_agents_for_task(:unknown, :unknown, :text)

      assert agents == []
    end

    test "sorts by match score descending" do
      agents = Registry.find_agents_for_task(:osint, :extract_email, :text)

      # Higher confidence agent should be first
      assert hd(agents).agent_id == "osint-1"
    end
  end

  describe "get_agent_capabilities/1" do
    test "returns capabilities for registered agent" do
      capabilities = [
        %{domain: :osint, action: :search},
        %{domain: :osint, action: :analyze}
      ]
      :ok = Registry.register_agent("search-agent", capabilities)

      assert {:ok, caps} = Registry.get_agent_capabilities("search-agent")
      assert length(caps) == 2
    end

    test "returns error for unknown agent" do
      assert {:error, :not_found} = Registry.get_agent_capabilities("unknown")
    end
  end

  describe "update_performance_metrics/4" do
    setup do
      Registry.register_agent("perf-agent", [
        %{domain: :test, action: :test}
      ])
      :ok
    end

    test "updates metrics on success" do
      :ok = Registry.update_performance_metrics("perf-agent", true, 1000)

      {:ok, metrics} = Registry.get_performance_metrics("perf-agent")
      assert metrics.total_executions == 1
      assert metrics.successful_executions == 1
      assert metrics.failed_executions == 0
      assert metrics.avg_duration_ms == 1000
      assert metrics.success_rate == 1.0
    end

    test "updates metrics on failure" do
      :ok = Registry.update_performance_metrics("perf-agent", false, 500)

      {:ok, metrics} = Registry.get_performance_metrics("perf-agent")
      assert metrics.total_executions == 1
      assert metrics.successful_executions == 0
      assert metrics.failed_executions == 1
      assert metrics.success_rate == 0.0
    end

    test "calculates running averages" do
      :ok = Registry.update_performance_metrics("perf-agent", true, 1000)
      :ok = Registry.update_performance_metrics("perf-agent", true, 2000)

      {:ok, metrics} = Registry.get_performance_metrics("perf-agent")
      assert metrics.total_executions == 2
      assert metrics.avg_duration_ms == 1500
    end

    test "triggers circuit breaker after failures" do
      # 5 consecutive failures should open circuit breaker
      for _ <- 1..5 do
        :ok = Registry.update_performance_metrics("perf-agent", false, 100)
      end

      {:ok, metrics} = Registry.get_performance_metrics("perf-agent")
      assert metrics.circuit_breaker == :open
      assert metrics.circuit_failures == 5
    end

    test "success resets circuit breaker" do
      # Cause some failures
      for _ <- 1..3 do
        :ok = Registry.update_performance_metrics("perf-agent", false, 100)
      end

      # Success should reset
      :ok = Registry.update_performance_metrics("perf-agent", true, 100)

      {:ok, metrics} = Registry.get_performance_metrics("perf-agent")
      assert metrics.circuit_breaker == :closed
      assert metrics.circuit_failures == 0
    end
  end

  describe "reset_circuit_breaker/1" do
    test "resets open circuit breaker" do
      Registry.register_agent("circuit-agent", [%{domain: :test, action: :test}])

      # Open circuit breaker
      for _ <- 1..5 do
        Registry.update_performance_metrics("circuit-agent", false, 100)
      end

      {:ok, metrics1} = Registry.get_performance_metrics("circuit-agent")
      assert metrics1.circuit_breaker == :open

      # Reset
      :ok = Registry.reset_circuit_breaker("circuit-agent")

      {:ok, metrics2} = Registry.get_performance_metrics("circuit-agent")
      assert metrics2.circuit_breaker == :closed
      assert metrics2.circuit_failures == 0
    end
  end

  describe "list_registered_agents/0" do
    test "returns all registered agents" do
      Registry.register_agent("agent-a", [%{domain: :a, action: :a}])
      Registry.register_agent("agent-b", [%{domain: :b, action: :b}])

      agents = Registry.list_registered_agents()

      assert length(agents) >= 2
      agent_ids = Enum.map(agents, & &1.agent_id)
      assert "agent-a" in agent_ids
      assert "agent-b" in agent_ids
    end
  end

  describe "get_statistics/0" do
    test "returns registry statistics" do
      Registry.register_agent("stat-agent-1", [%{domain: :a, action: :a}])
      Registry.register_agent("stat-agent-2", [
        %{domain: :b, action: :b},
        %{domain: :b, action: :c}
      ])

      stats = Registry.get_statistics()

      assert stats.registered_agents >= 2
      assert stats.total_capabilities >= 3
      assert is_integer(stats.uptime_seconds)
    end
  end

  describe "circuit breaker filtering" do
    setup do
      Registry.register_agent("healthy-agent", [
        %{domain: :test, action: :test, input_types: [:text]}
      ])

      Registry.register_agent("failing-agent", [
        %{domain: :test, action: :test, input_types: [:text]}
      ])

      # Open circuit breaker for failing agent
      for _ <- 1..5 do
        Registry.update_performance_metrics("failing-agent", false, 100)
      end

      :ok
    end

    test "excludes agents with open circuit breaker by default" do
      agents = Registry.find_agents_for_task(:test, :test, :text)

      agent_ids = Enum.map(agents, & &1.agent_id)
      assert "healthy-agent" in agent_ids
      refute "failing-agent" in agent_ids
    end

    test "includes agents with open circuit breaker when option set" do
      agents = Registry.find_agents_for_task(:test, :test, :text, exclude_circuit_open: false)

      agent_ids = Enum.map(agents, & &1.agent_id)
      assert "healthy-agent" in agent_ids
      assert "failing-agent" in agent_ids
    end
  end
end
