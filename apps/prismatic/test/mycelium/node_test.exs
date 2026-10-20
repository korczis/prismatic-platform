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
      # A missing table answers :undefined, and `:undefined > 0` is true (#2110),
      # so match the measured size instead of comparing the raw :ets.info/2 value.
      assert {:ok, patterns_count} = PrismaticCore.Utils.EtsInfo.size(state.patterns_table)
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

    # REGRESSION (#2110): the freshness check ran :ets.foldl/3 on the patterns
    # table even after the existence check had found it missing, so the health
    # check raised (taking the node down) instead of answering
    # :patterns_table_unavailable.
    test "health check reports a missing patterns table instead of crashing" do
      {:ok, pid} = Node.start_link(name: :test_node_missing_table)

      gone = :ets.new(:node_test_gone_table, [:set, :public])
      :ets.delete(gone)

      original = :sys.get_state(pid).patterns_table
      :sys.replace_state(pid, &%{&1 | patterns_table: gone})

      assert {:degraded, issues} = GenServer.call(pid, :health_check, 5_000)
      assert :patterns_table_unavailable in issues
      assert Process.alive?(pid)

      :sys.replace_state(pid, &%{&1 | patterns_table: original})
      GenServer.stop(pid)
    end
  end
end
