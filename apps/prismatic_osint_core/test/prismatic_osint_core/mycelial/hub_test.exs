defmodule PrismaticOsintCore.Mycelial.HubTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Mycelial.Hub

  @moduletag :mycelial

  setup do
    # Start the hub with a unique name to avoid conflicts
    name = :"hub_test_#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = Hub.start_link(name: name)

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000)
    end)

    %{pid: pid, name: name}
  end

  describe "start_link/1" do
    test "starts the hub GenServer" do
      name = :"hub_start_test_#{:erlang.unique_integer([:positive])}"
      {:ok, pid} = Hub.start_link(name: name)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts with initial domains" do
      name = :"hub_init_domains_#{:erlang.unique_integer([:positive])}"

      {:ok, pid} =
        Hub.start_link(
          name: name,
          domains: [
            {:czech_legal, %{priority: :high, sources: 9}},
            {:network, %{priority: :medium, sources: 7}}
          ]
        )

      assert Process.alive?(pid)

      health = GenServer.call(name, :get_network_health, 5_000)
      assert {:ok, health_map} = health
      assert health_map.domain_count == 2
      assert Map.has_key?(health_map.domains, :czech_legal)
      assert Map.has_key?(health_map.domains, :network)

      GenServer.stop(pid)
    end
  end

  describe "register_domain/2" do
    test "registers a new domain coordinator", %{name: name} do
      result =
        GenServer.call(
          name,
          {:register_domain, :czech_legal,
           %{
             priority: :high,
             sources: 9,
             module: nil
           }},
          5_000
        )

      assert result == :ok

      {:ok, health} = GenServer.call(name, :get_network_health, 5_000)
      assert health.domain_count == 1
      assert Map.has_key?(health.domains, :czech_legal)
    end

    test "registers multiple domains", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)
      GenServer.call(name, {:register_domain, :visitor, %{priority: :high, sources: 48}}, 5_000)

      {:ok, health} = GenServer.call(name, :get_network_health, 5_000)
      assert health.domain_count == 3
    end

    test "domain config has correct defaults", %{name: name} do
      GenServer.call(name, {:register_domain, :test_domain, %{sources: 5}}, 5_000)

      {:ok, health} = GenServer.call(name, :get_network_health, 5_000)
      domain = health.domains[:test_domain]

      assert domain.score == 1.0
      assert domain.status == :active
      assert domain.priority == :medium
      assert domain.sources == 5
    end
  end

  describe "propagate_signal/2" do
    setup %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)
      GenServer.call(name, {:register_domain, :visitor, %{priority: :high, sources: 48}}, 5_000)
      :ok
    end

    test "propagates signal to all domains except origin", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:propagate_signal, :source_degraded,
           %{
             origin_domain: :czech_legal,
             source_id: :ares,
             severity: :warning
           }},
          5_000
        )

      assert result.signal_id =~ "sig_"
      assert :network in result.propagated_to
      assert :visitor in result.propagated_to
      refute :czech_legal in result.propagated_to
      assert result.total_targets == 2
    end

    test "records signal in history", %{name: name} do
      GenServer.call(
        name,
        {:propagate_signal, :drift_detected,
         %{
           origin_domain: :network,
           drift_type: :html_structure_change
         }},
        5_000
      )

      {:ok, health} = GenServer.call(name, :get_network_health, 5_000)
      assert health.total_signals_processed >= 1
    end

    test "handles all signal types", %{name: name} do
      signal_types = [
        :source_degraded,
        :drift_detected,
        :fix_propagated,
        :pattern_learned,
        :consensus_required,
        :threat_detected
      ]

      for signal_type <- signal_types do
        {:ok, result} =
          GenServer.call(
            name,
            {:propagate_signal, signal_type,
             %{
               origin_domain: :czech_legal,
               details: %{test: true}
             }},
            5_000
          )

        assert result.signal_id =~ "sig_"
        assert result.total_targets == 2
      end
    end
  end

  describe "detect_cross_domain_drift/0" do
    test "returns empty list when no drift patterns exist", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)

      {:ok, drifts} = GenServer.call(name, :detect_cross_domain_drift, 5_000)
      assert is_list(drifts)
    end

    test "returns results as list of maps", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      {:ok, drifts} = GenServer.call(name, :detect_cross_domain_drift, 5_000)
      assert is_list(drifts)
    end
  end

  describe "apply_cross_domain_fix/2" do
    setup %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)
      :ok
    end

    test "propagates fix to applicable domains", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:apply_cross_domain_fix, :rate_limit_adjustment,
           %{
             origin_domain: :czech_legal,
             strategy: :exponential_backoff,
             parameters: %{base_delay_ms: 1000}
           }},
          5_000
        )

      assert result.fix_type == :rate_limit_adjustment
      assert is_integer(result.successful)
      assert is_integer(result.failed)
    end
  end

  describe "get_network_health/0" do
    test "returns health when no domains registered", %{name: name} do
      {:ok, health} = GenServer.call(name, :get_network_health, 5_000)

      assert health.overall_score == 0.0
      assert health.overall_status == :critical
      assert health.domain_count == 0
      assert health.domains == %{}
    end

    test "returns correct health with registered domains", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)

      {:ok, health} = GenServer.call(name, :get_network_health, 5_000)

      assert health.overall_score == 1.0
      assert health.overall_status == :healthy
      assert health.domain_count == 2
      assert is_integer(health.uptime_seconds)
      assert %DateTime{} = health.last_updated
    end

    test "includes learned patterns count", %{name: name} do
      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)

      GenServer.call(
        name,
        {:learn_pattern, :network,
         %{
           type: :test_pattern,
           effectiveness: 0.9
         }},
        5_000
      )

      {:ok, health} = GenServer.call(name, :get_network_health, 5_000)
      assert health.learned_patterns[:network] == 1
    end
  end

  describe "get_topology/0" do
    test "returns topology with hub node", %{name: name} do
      {:ok, topology} = GenServer.call(name, :get_topology, 5_000)

      assert is_list(topology.nodes)
      assert Enum.any?(topology.nodes, &(&1.id == :hub))
      assert topology.total_nodes >= 1
    end

    test "includes registered domains as nodes", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)

      {:ok, topology} = GenServer.call(name, :get_topology, 5_000)

      domain_ids = Enum.map(topology.nodes, & &1.id)
      assert :hub in domain_ids
      assert :czech_legal in domain_ids
      assert :network in domain_ids
      assert topology.total_nodes == 3
    end

    test "includes hub-to-domain edges", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      {:ok, topology} = GenServer.call(name, :get_topology, 5_000)

      hub_edges = Enum.filter(topology.edges, &(&1.from == :hub))
      assert hub_edges != []
    end

    test "includes signal flow edges after propagation", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)

      GenServer.call(
        name,
        {:propagate_signal, :source_degraded,
         %{
           origin_domain: :czech_legal,
           source_id: :ares
         }},
        5_000
      )

      {:ok, topology} = GenServer.call(name, :get_topology, 5_000)

      signal_edges = Enum.filter(topology.edges, &(&1.type == :signal_flow))
      assert signal_edges != []
    end

    test "calculates network density", %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)

      {:ok, topology} = GenServer.call(name, :get_topology, 5_000)

      assert is_float(topology.density)
      assert topology.density >= 0.0
      assert topology.density <= 1.0
    end
  end

  describe "learn_pattern/2" do
    setup %{name: name} do
      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)
      :ok
    end

    test "stores learned pattern for registered domain", %{name: name} do
      result =
        GenServer.call(
          name,
          {:learn_pattern, :network,
           %{
             type: :scan_optimization,
             strategy: :parallel_port_scan,
             effectiveness: 0.92
           }},
          5_000
        )

      assert result == :ok

      {:ok, patterns} = GenServer.call(name, {:get_learned_patterns, :network}, 5_000)
      assert length(patterns) == 1
      assert hd(patterns).type == :scan_optimization
    end

    test "rejects pattern for unregistered domain", %{name: name} do
      result =
        GenServer.call(
          name,
          {:learn_pattern, :unknown_domain,
           %{
             type: :test,
             effectiveness: 0.5
           }},
          5_000
        )

      assert result == {:error, :domain_not_registered}
    end

    test "stores multiple patterns", %{name: name} do
      GenServer.call(name, {:learn_pattern, :network, %{type: :pattern_1}}, 5_000)
      GenServer.call(name, {:learn_pattern, :network, %{type: :pattern_2}}, 5_000)
      GenServer.call(name, {:learn_pattern, :network, %{type: :pattern_3}}, 5_000)

      {:ok, patterns} = GenServer.call(name, {:get_learned_patterns, :network}, 5_000)
      assert length(patterns) == 3
    end

    test "adds timestamp to learned patterns", %{name: name} do
      GenServer.call(name, {:learn_pattern, :network, %{type: :test_pattern}}, 5_000)

      {:ok, [pattern | _]} = GenServer.call(name, {:get_learned_patterns, :network}, 5_000)
      assert %DateTime{} = pattern.learned_at
    end
  end

  describe "get_learned_patterns/1" do
    setup %{name: name} do
      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)
      GenServer.call(name, {:register_domain, :visitor, %{priority: :high, sources: 48}}, 5_000)
      :ok
    end

    test "returns patterns for specific domain", %{name: name} do
      GenServer.call(name, {:learn_pattern, :network, %{type: :net_pattern}}, 5_000)
      GenServer.call(name, {:learn_pattern, :visitor, %{type: :vis_pattern}}, 5_000)

      {:ok, network_patterns} = GenServer.call(name, {:get_learned_patterns, :network}, 5_000)
      assert length(network_patterns) == 1
      assert hd(network_patterns).type == :net_pattern
    end

    test "returns all patterns across domains", %{name: name} do
      GenServer.call(name, {:learn_pattern, :network, %{type: :net_pattern}}, 5_000)
      GenServer.call(name, {:learn_pattern, :visitor, %{type: :vis_pattern}}, 5_000)

      {:ok, all_patterns} = GenServer.call(name, {:get_learned_patterns, :all}, 5_000)
      assert length(all_patterns) == 2

      domains = Enum.map(all_patterns, & &1.domain)
      assert :network in domains
      assert :visitor in domains
    end

    test "returns empty list for domain with no patterns", %{name: name} do
      {:ok, patterns} = GenServer.call(name, {:get_learned_patterns, :network}, 5_000)
      assert patterns == []
    end
  end

  describe "signal invariants" do
    setup %{name: name} do
      GenServer.call(
        name,
        {:register_domain, :czech_legal, %{priority: :high, sources: 9}},
        5_000
      )

      GenServer.call(name, {:register_domain, :network, %{priority: :medium, sources: 7}}, 5_000)
      :ok
    end

    test "signals have unique IDs", %{name: name} do
      {:ok, r1} =
        GenServer.call(
          name,
          {:propagate_signal, :source_degraded,
           %{
             origin_domain: :czech_legal
           }},
          5_000
        )

      {:ok, r2} =
        GenServer.call(
          name,
          {:propagate_signal, :source_degraded,
           %{
             origin_domain: :czech_legal
           }},
          5_000
        )

      assert r1.signal_id != r2.signal_id
    end

    test "signals never propagate back to origin", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:propagate_signal, :drift_detected,
           %{
             origin_domain: :network,
             drift_type: :response_change
           }},
          5_000
        )

      refute :network in result.propagated_to
    end

    test "signal propagation count equals target count minus failures", %{name: name} do
      {:ok, result} =
        GenServer.call(
          name,
          {:propagate_signal, :threat_detected,
           %{
             origin_domain: :czech_legal,
             threat_level: :high
           }},
          5_000
        )

      assert length(result.propagated_to) + length(result.failed) == result.total_targets
    end
  end
end
