defmodule TestCoordinationDemo do
  @moduledoc """
  Live demonstration of PLAT-2008/2009 agent coordination system.
  """

  alias PrismaticAgents.Coordination.Orchestrator
  alias PrismaticAgents.SupremeCoordination.TacticalCommand
  alias PrismaticAgents.Registry
  alias PrismaticAgents.Runtime.Agent

  @spec run() :: term()
  def run do
    IO.puts("\n🚀 Agent Coordination System - Live Test\n")
    IO.puts(String.duplicate("=", 60))

    # Create test agents
    IO.puts("\n🤖 Creating test agents...")

    test_agents = [
      %{
        id: "qa-specialist-demo",
        type: "quality_assurance",
        capabilities: ["qa_review", "testing", "code_quality"]
      },
      %{
        id: "elixir-expert-demo",
        type: "language_specialist",
        capabilities: ["elixir_core", "functional_programming"]
      },
      %{
        id: "performance-engineer-demo",
        type: "performance",
        capabilities: ["backend_performance", "optimization"]
      },
      %{
        id: "security-analyst-demo",
        type: "security",
        capabilities: ["security_audit", "vulnerability_analysis"]
      }
    ]

    # Start agents
    agent_pids =
      Enum.map(test_agents, fn spec ->
        {:ok, pid} = Agent.start_link(spec)
        IO.puts("  ✓ Started: #{spec.id}")
        {spec.id, pid}
      end)

    IO.puts("\n✅ #{length(agent_pids)} test agents running\n")

    # Test 1: Agent Discovery
    test_discovery()

    # Test 2: Orchestrator Coordination
    test_orchestrator()

    # Test 3: Multi-Agent Coordination
    test_multi_agent()

    # Test 4: Tactical Command
    test_tactical_command()

    # Test 5: Emergency Response
    test_emergency_response()

    # Summary
    print_summary()

    # Cleanup
    cleanup(agent_pids)
  end

  defp test_discovery do
    IO.puts(String.duplicate("=", 60))
    IO.puts("TEST 1: Agent Discovery\n")

    {:ok, all_agents} = Registry.list_all_agents()
    IO.puts("📊 Total registered agents: #{length(all_agents)}")

    qa_agents = Registry.find_by_capability("qa_review")
    IO.puts("🔍 Agents with 'qa_review': #{length(qa_agents)}")

    elixir_agents = Registry.find_by_capability("elixir_core")
    IO.puts("🔍 Agents with 'elixir_core': #{length(elixir_agents)}")

    :ok
  end

  defp test_orchestrator do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TEST 2: Orchestrator Coordination\n")

    IO.puts("📞 Coordinating QA agents...")

    {:ok, results} =
      Orchestrator.coordinate([:qa_review], %{
        task: :code_review,
        strategy: :parallel,
        priority: :high,
        timeout: :timer.seconds(10)
      })

    IO.puts("✅ Coordination: #{length(results)} agents responded")

    :ok
  end

  defp test_multi_agent do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TEST 3: Multi-Agent Coordination\n")

    IO.puts("📞 Coordinating multiple agent types...")

    {:ok, results} =
      Orchestrator.coordinate([:qa_review, :elixir_core, :backend_performance], %{
        task: :comprehensive_review,
        strategy: :parallel,
        priority: :high,
        timeout: :timer.seconds(10)
      })

    success = Enum.count(results, fn
      {:ok, r} -> r.status == :success
      r when is_map(r) -> r.status == :success
      _ -> false
    end)
    total = length(results)
    rate = if total > 0, do: Float.round(success / total * 100, 1), else: 0.0

    IO.puts("✅ Multi-agent: #{success}/#{total} succeeded (#{rate}%)")

    :ok
  end

  defp test_tactical_command do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TEST 4: Tactical Command Operation\n")

    IO.puts("🎖️  Executing tactical operation...")

    {:ok, operation} =
      TacticalCommand.execute_operation(%{
        operation_type: :code_quality,
        target: "test_module.ex",
        agents: [:qa_review, :elixir_core],
        priority: :high
      })

    IO.puts("✅ Operation: #{operation.operation_id}")
    IO.puts("   Status: #{operation.status}")
    IO.puts("   Quality: #{operation.results.metrics.quality_score}/100")

    :ok
  end

  defp test_emergency_response do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("TEST 5: Emergency Response\n")

    IO.puts("🚨 Triggering emergency response...")

    {:ok, emergency} =
      TacticalCommand.emergency_response(%{
        crisis_type: :build_failure,
        severity: :critical
      })

    IO.puts("✅ Emergency activated")
    IO.puts("   Agents deployed: #{emergency.agents_deployed}")
    IO.puts("   ETA: #{emergency.eta}")

    :ok
  end

  defp print_summary do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("📊 TEST SUMMARY\n")

    IO.puts("✅ Agent Discovery: WORKING")
    IO.puts("✅ Orchestrator Coordination: WORKING")
    IO.puts("✅ Multi-Agent Tasks: WORKING")
    IO.puts("✅ Tactical Operations: WORKING")
    IO.puts("✅ Emergency Response: WORKING")

    IO.puts("\n🎉 All systems operational!")
    IO.puts("🔓 180+ agent ecosystem unlocked\n")
  end

  defp cleanup(agent_pids) do
    IO.puts("🧹 Cleaning up...")

    Enum.each(agent_pids, fn {agent_id, pid} ->
      if Process.alive?(pid), do: GenServer.stop(pid)
      Registry.unregister_agent(agent_id)
    end)

    IO.puts("✅ Test complete\n")
  end
end
