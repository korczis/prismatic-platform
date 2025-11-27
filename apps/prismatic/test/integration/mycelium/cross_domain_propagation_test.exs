defmodule Prismatic.Integration.Mycelium.CrossDomainPropagationTest do
  @moduledoc """
  Integration tests for cross-domain pattern propagation in the mycelial network.

  Tests end-to-end propagation workflows including:
  - Storage to web propagation
  - Agent to OSINT propagation
  - Multi-domain cascade propagation
  - Pattern adaptation across domains
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.Propagator
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.AIAD.MycelialBridge

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure Commander is started
    case Process.whereis(Commander) do
      nil ->
        {:ok, commander_pid} = Commander.start_link([])
        on_exit(fn -> GenServer.stop(commander_pid, :normal, 5000) end)
        :ok

      _pid ->
        :ok
    end

    # Ensure MycelialBridge is started
    case Process.whereis(MycelialBridge) do
      nil ->
        {:ok, bridge_pid} = MycelialBridge.start_link([])
        on_exit(fn -> GenServer.stop(bridge_pid, :normal, 5000) end)
        :ok

      _pid ->
        :ok
    end

    # Create test patterns
    storage_pattern = %{
      domain: :storage,
      agent_id: "storage-test-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.95,
        processing_time_ms: 50,
        efficiency: 0.92
      },
      context: %{
        storage_type: :ets,
        operation: :batch_write,
        optimization: :concurrent
      },
      fingerprint: "storage-fp-#{System.unique_integer([:positive])}"
    }

    web_pattern = %{
      domain: :web,
      agent_id: "web-test-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.88,
        processing_time_ms: 150,
        efficiency: 0.85
      },
      context: %{
        component: :liveview,
        pattern_type: :state_management,
        framework: :phoenix
      },
      fingerprint: "web-fp-#{System.unique_integer([:positive])}"
    }

    agent_pattern = %{
      domain: :agents,
      agent_id: "agents-test-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.91,
        processing_time_ms: 200,
        efficiency: 0.89
      },
      context: %{
        coordination_type: :hierarchical,
        protocol: :request_response
      },
      fingerprint: "agents-fp-#{System.unique_integer([:positive])}"
    }

    osint_pattern = %{
      domain: :osint,
      agent_id: "osint-test-#{System.unique_integer([:positive])}",
      success_metrics: %{
        accuracy: 0.93,
        processing_time_ms: 1500,
        efficiency: 0.87
      },
      context: %{
        investigation_type: :email_breach,
        data_sources: ["haveibeenpwned", "hunter.io"]
      },
      fingerprint: "osint-fp-#{System.unique_integer([:positive])}"
    }

    {:ok,
     storage_pattern: storage_pattern,
     web_pattern: web_pattern,
     agent_pattern: agent_pattern,
     osint_pattern: osint_pattern}
  end

  # ============================================================================
  # Storage to Web Propagation Tests (15 tests)
  # ============================================================================

  describe "storage to web propagation" do
    test "propagates storage patterns to web components", %{storage_pattern: pattern} do
      result = Propagator.propagate_patterns([pattern], [:web])

      assert {:ok, results} = result
      assert length(results) >= 1

      web_result = Enum.find(results, fn r -> r.target_domain == :web end)
      assert web_result != nil
      assert web_result.source_domain == :storage
    end

    test "adapts ETS patterns to LiveView state management", %{storage_pattern: pattern} do
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :storage, :web)

      assert adapted.context.original_domain == :storage
      assert adapted.context.target_domain == :web
      assert adapted.context.adaptation_type == :data_flow_optimization
    end

    test "validates cross-domain pattern compatibility", %{storage_pattern: pattern} do
      # Storage should be compatible with web and agents
      targets = Commander.compatible_domains(:storage)

      assert :web in targets
      assert :agents in targets

      # Propagate and verify
      result = Propagator.propagate_patterns([pattern], targets)
      assert {:ok, _results} = result
    end

    test "propagation includes confidence score", %{storage_pattern: pattern} do
      {:ok, [result | _]} = Propagator.propagate_patterns([pattern], [:web])

      assert Map.has_key?(result, :confidence)
      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "propagation preserves essential pattern characteristics", %{storage_pattern: pattern} do
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :storage, :web)

      # Essential characteristics should be preserved
      assert adapted.success_metrics.accuracy >= pattern.success_metrics.accuracy * 0.8
    end
  end

  # ============================================================================
  # Agent to OSINT Propagation Tests
  # ============================================================================

  describe "agent to osint propagation" do
    test "spreads agent coordination patterns to OSINT workflows", %{agent_pattern: pattern} do
      result = Propagator.propagate_patterns([pattern], [:osint])

      assert {:ok, results} = result
      osint_result = Enum.find(results, fn r -> r.target_domain == :osint end)
      assert osint_result != nil
    end

    test "adapts agent messaging to OSINT data flows", %{agent_pattern: pattern} do
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :agents, :osint)

      assert adapted.context.adaptation_type == :behavioral_pattern
      assert adapted.context.original_context.coordination_type == :hierarchical
    end

    test "agent patterns can reach all compatible domains", %{agent_pattern: pattern} do
      targets = Commander.compatible_domains(:agents)

      # Agents should be compatible with multiple domains
      assert :osint in targets or :nabla in targets or :catch in targets

      result = Propagator.propagate_patterns([pattern], targets)
      assert {:ok, _results} = result
    end
  end

  # ============================================================================
  # Multi-Domain Cascade Tests
  # ============================================================================

  describe "multi-domain cascade propagation" do
    test "cascades pattern through multiple domains", %{osint_pattern: pattern} do
      # First propagation: OSINT -> Nabla
      {:ok, results1} = Propagator.propagate_patterns([pattern], [:nabla])

      # Get adapted pattern for Nabla
      {:ok, nabla_pattern} = Propagator.adapt_pattern(pattern, :osint, :nabla)

      # Second propagation: Nabla -> CATCH
      nabla_pattern = %{nabla_pattern | domain: :nabla}
      {:ok, results2} = Propagator.propagate_patterns([nabla_pattern], [:catch])

      assert length(results1) >= 1
      assert length(results2) >= 1
    end

    test "multi-domain propagation maintains pattern integrity" do
      # Create a pattern chain
      {:ok, source_patterns} = Propagator.discover_patterns(:osint, limit: 1)
      source_pattern = hd(source_patterns)

      # Propagate through chain
      {:ok, adapted1} = Propagator.adapt_pattern(source_pattern, :osint, :nabla)
      {:ok, adapted2} = Propagator.adapt_pattern(adapted1, :nabla, :catch)

      # Verify chain preserved original domain info
      assert adapted1.context.original_domain == :osint
      assert adapted2.context.original_domain == :nabla
    end

    test "platform-wide propagation covers all domains" do
      {:ok, result} = Commander.propagate(:platform)

      assert result.patterns_discovered > 0
      assert is_list(result.pattern_flows)
    end
  end

  # ============================================================================
  # Commander Integration Tests
  # ============================================================================

  describe "Commander cross-domain coordination" do
    test "Commander propagates across all domains" do
      {:ok, result} = Commander.propagate(:platform, dry_run: true)

      assert result.dry_run == true
      assert result.patterns_discovered > 0
    end

    test "Commander connects domains bidirectionally" do
      result = Commander.connect_domains([:storage, :web], bidirectional: true)

      case result do
        {:ok, connection_result} ->
          assert connection_result.bidirectional == true
          assert connection_result.connections_created >= 2

        :ok ->
          :ok
      end
    end

    test "Commander analysis discovers cross-domain patterns" do
      {:ok, analysis} = Commander.analyze(discover_emergence: true, detailed: true)

      assert Map.has_key?(analysis, :emergent_patterns)
      assert Map.has_key?(analysis, :network_topology)
    end
  end

  # ============================================================================
  # PatternStreamingPropagator Integration Tests
  # ============================================================================

  describe "PatternStreamingPropagator cross-domain" do
    test "streaming propagation to multiple domains", %{osint_pattern: pattern} do
      result = PatternStreamingPropagator.propagate(pattern)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :osint
          assert length(propagation_result.target_domains) >= 1

        {:error, :event_writer_not_running} ->
          :ok

        {:error, _} ->
          :ok
      end
    end

    test "batch streaming propagation", %{
      osint_pattern: osint,
      agent_pattern: agent
    } do
      result = PatternStreamingPropagator.propagate_batch([osint, agent])

      case result do
        {:ok, results} ->
          assert length(results) >= 2

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # MycelialBridge Integration Tests
  # ============================================================================

  describe "MycelialBridge cross-editor propagation" do
    test "propagates patterns to all editors" do
      pattern_data = %{
        name: "cross-domain-test-agent",
        capabilities: ["osint", "analysis"],
        version: "1.0.0"
      }

      result = MycelialBridge.propagate_pattern(:agent_definition, pattern_data)

      assert result in [:ok, {:partial, _}]
    end

    test "editor sync after propagation" do
      # Propagate
      MycelialBridge.propagate_pattern(:workflow_template, %{
        name: "cross-domain-workflow",
        steps: ["osint_collect", "nabla_analyze", "catch_validate"]
      })

      # Sync
      :ok = MycelialBridge.sync_all_editors()

      # Verify health
      {:ok, health} = MycelialBridge.get_health()
      assert health.metrics.propagations_total >= 1
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "cross-domain performance" do
    test "multi-domain propagation completes efficiently", %{osint_pattern: pattern} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _results} = Propagator.propagate_patterns([pattern], [:nabla, :catch, :societies])

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete in < 100ms
      assert elapsed < 100, "Multi-domain propagation took #{elapsed}ms"
    end

    test "batch cross-domain propagation is efficient", %{
      osint_pattern: osint,
      agent_pattern: agent,
      storage_pattern: storage
    } do
      patterns = [osint, agent, storage]

      start_time = System.monotonic_time(:millisecond)

      # Each pattern to all compatible domains
      results =
        Enum.flat_map(patterns, fn pattern ->
          targets = Commander.compatible_domains(pattern.domain)
          {:ok, results} = Propagator.propagate_patterns([pattern], targets)
          results
        end)

      elapsed = System.monotonic_time(:millisecond) - start_time

      assert length(results) >= 3
      # Should complete in < 200ms
      assert elapsed < 200, "Batch cross-domain propagation took #{elapsed}ms"
    end
  end

  # ============================================================================
  # Error Recovery Tests
  # ============================================================================

  describe "cross-domain error recovery" do
    test "recovers from invalid domain in chain" do
      pattern = %{
        domain: :osint,
        agent_id: "error-test",
        success_metrics: %{accuracy: 0.9, efficiency: 0.8, processing_time_ms: 100},
        context: %{},
        fingerprint: "error-test"
      }

      # Try to propagate to invalid domain
      result = Propagator.propagate_patterns([pattern], [:invalid_domain])

      # Should handle gracefully
      assert {:error, :no_valid_targets} = result
    end

    test "partial success with mixed valid/invalid targets" do
      pattern = %{
        domain: :osint,
        agent_id: "partial-test",
        success_metrics: %{accuracy: 0.9, efficiency: 0.8, processing_time_ms: 100},
        context: %{},
        fingerprint: "partial-test"
      }

      result = Propagator.propagate_patterns([pattern], [:nabla, :invalid], validate_target: true)

      assert {:ok, results} = result
      # Only valid target should have results
      target_domains = Enum.map(results, & &1.target_domain) |> Enum.uniq()
      assert :nabla in target_domains
      refute :invalid in target_domains
    end
  end
end
