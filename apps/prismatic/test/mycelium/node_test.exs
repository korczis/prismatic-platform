defmodule Prismatic.Mycelium.NodeTest do
  use ExUnit.Case, async: true
  alias Prismatic.Mycelium.Node

  describe "MycelialNode" do
    test "starts successfully" do
      assert {:ok, pid} = Node.start_link(name: :test_node)
      assert Process.alive?(pid)

      # Clean shutdown
      GenServer.stop(pid)
    end

    test "reports pattern discovery" do
      {:ok, pid} = Node.start_link(name: :test_node_pattern)

      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{
          accuracy: 0.95,
          speed: 1200,
          completeness: 0.88,
          efficiency: 0.85
        },
        context: %{
          investigation_type: :email_breach,
          target_domain: "example.com",
          data_sources: ["haveibeenpwned", "hunter.io"]
        }
      }

      assert :ok = GenServer.call(pid, {:pattern_discovered, pattern}, 5_000)

      # Verify pattern was stored
      state = :sys.get_state(pid)
      patterns_count = :ets.info(state.patterns_table, :size)
      assert patterns_count > 0

      GenServer.stop(pid)
    end

    test "gets network state" do
      {:ok, pid} = Node.start_link(name: :test_node_state)

      network_state = GenServer.call(pid, :get_network_state, 5_000)

      assert %{
               patterns_count: _,
               active_domains: [:osint, :nabla, :catch, :societies],
               propagation_rate: _,
               average_fitness: _,
               evolution_cycle: 0
             } = network_state

      GenServer.stop(pid)
    end

    test "health check returns healthy" do
      {:ok, pid} = Node.start_link(name: :test_node_health)

      assert :healthy = GenServer.call(pid, :health_check, 5_000)

      GenServer.stop(pid)
    end
  end
end
