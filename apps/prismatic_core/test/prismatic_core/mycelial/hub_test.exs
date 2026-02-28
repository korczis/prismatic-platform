defmodule PrismaticCore.Mycelial.HubTest do
  @moduledoc """
  Tests for PrismaticCore.Mycelial.Hub module.

  Validates hub coordination, domain management, signal processing,
  health monitoring, and learning capabilities.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Mycelial.{Hub, Signal}

  setup do
    # Start hub without PubSub for testing
    {:ok, hub} = Hub.start_link(
      pubsub: nil,
      auto_start_router: true,
      health_check_interval: 60_000
    )
    %{hub: hub}
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      {:ok, hub} = Hub.start_link(pubsub: nil, auto_start_router: false)
      assert Process.alive?(hub)
      Hub.stop(hub)
    end

    test "starts with custom name" do
      {:ok, hub} = Hub.start_link(name: :test_hub, pubsub: nil, auto_start_router: false)
      assert Process.whereis(:test_hub) != nil
      Hub.stop(hub)
    end

    test "initializes with all domains registered" do
      {:ok, hub} = Hub.start_link(pubsub: nil, auto_start_router: false)

      status = Hub.status(hub)
      assert status.domains_registered >= 13

      Hub.stop(hub)
    end
  end

  describe "register_domain/4" do
    test "registers a new domain", %{hub: hub} do
      assert :ok = Hub.register_domain(hub, :custom_domain)

      {:ok, health} = Hub.domain_health(hub, :custom_domain)
      assert health.status == :unknown
    end

    test "registers domain with coordinator", %{hub: hub} do
      coordinator = spawn(fn -> Process.sleep(10_000) end)
      assert :ok = Hub.register_domain(hub, :coordinated_domain, coordinator)

      Hub.stop(hub)
      Process.exit(coordinator, :kill)
    end

    test "registers domain with specific type", %{hub: hub} do
      assert :ok = Hub.register_domain(hub, :my_osint, nil, domain_type: :osint)

      status = Hub.status(hub)
      assert Map.get(status.domains_by_type, :osint, 0) > 0
    end
  end

  describe "unregister_domain/2" do
    test "unregisters a domain", %{hub: hub} do
      :ok = Hub.register_domain(hub, :temp_domain)
      assert :ok = Hub.unregister_domain(hub, :temp_domain)

      assert {:error, :not_found} = Hub.domain_health(hub, :temp_domain)
    end
  end

  describe "process_signal/3" do
    test "processes a valid signal", %{hub: hub} do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      assert :ok = Hub.process_signal(hub, signal)
    end

    test "updates domain signal stats", %{hub: hub} do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      :ok = Hub.process_signal(hub, signal)

      {:ok, health} = Hub.domain_health(hub, :osint_sources)
      assert health.signal_count >= 1
    end

    test "returns error when propagation paused", %{hub: hub} do
      :ok = Hub.pause_propagation(hub)

      signal = Signal.new(:drift_detected, :osint_sources, %{})
      assert {:error, :propagation_paused} = Hub.process_signal(hub, signal)

      :ok = Hub.resume_propagation(hub)
    end

    test "returns error when domain isolated", %{hub: hub} do
      :ok = Hub.isolate_domain(hub, :osint_sources)

      signal = Signal.new(:drift_detected, :osint_sources, %{})
      assert {:error, :domain_isolated} = Hub.process_signal(hub, signal)

      :ok = Hub.reconnect_domain(hub, :osint_sources)
    end
  end

  describe "process_signal_async/3" do
    test "processes signal asynchronously", %{hub: hub} do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      assert :ok = Hub.process_signal_async(hub, signal)

      # Give time for async processing
      Process.sleep(10)

      status = Hub.status(hub)
      assert status.metrics.signals_processed >= 1
    end
  end

  describe "network_health/1" do
    test "returns network health status", %{hub: hub} do
      health = Hub.network_health(hub)

      assert Map.has_key?(health, :overall)
      assert Map.has_key?(health, :score)
      assert Map.has_key?(health, :domains)
      assert health.overall in [:healthy, :degraded, :unhealthy, :critical, :unknown]
    end

    test "health improves after processing signals", %{hub: hub} do
      # Process several signals to mark domains as healthy
      signals = [
        Signal.new(:drift_detected, :osint_sources, %{}),
        Signal.new(:pattern_learned, :bifurcation, %{}),
        Signal.new(:knowledge_update, :blackboard, %{})
      ]

      Enum.each(signals, fn signal ->
        Hub.process_signal(hub, signal)
      end)

      # Trigger health check
      send(hub, :health_check)
      Process.sleep(50)

      health = Hub.network_health(hub)
      assert health.score > 0.0
    end
  end

  describe "domain_health/2" do
    test "returns health for registered domain", %{hub: hub} do
      {:ok, health} = Hub.domain_health(hub, :osint_sources)

      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :signal_count)
    end

    test "returns error for unknown domain", %{hub: hub} do
      assert {:error, :not_found} = Hub.domain_health(hub, :nonexistent_domain)
    end
  end

  describe "status/1" do
    test "returns comprehensive status", %{hub: hub} do
      status = Hub.status(hub)

      assert is_integer(status.domains_registered)
      assert is_map(status.domains_by_type)
      assert is_map(status.health)
      assert is_map(status.learning)
      assert is_boolean(status.trinity_compliant)
      assert is_boolean(status.propagation_paused)
      assert is_list(status.isolated_domains)
      assert is_map(status.metrics)
    end
  end

  describe "learning_state/1" do
    test "returns learning state", %{hub: hub} do
      learning = Hub.learning_state(hub)

      assert Map.has_key?(learning, :patterns_learned)
      assert Map.has_key?(learning, :correlations)
      assert Map.has_key?(learning, :confidence_avg)
      assert Map.has_key?(learning, :last_update)
    end
  end

  describe "record_pattern/4" do
    test "records a pattern", %{hub: hub} do
      initial_learning = Hub.learning_state(hub)

      :ok = Hub.record_pattern(hub, :drift_detection, %{
        features: %{variance: 0.5}
      }, confidence: 0.85)

      # Give time for async processing
      Process.sleep(10)

      final_learning = Hub.learning_state(hub)
      assert final_learning.patterns_learned > initial_learning.patterns_learned
    end
  end

  describe "find_patterns/4" do
    test "finds recorded patterns", %{hub: hub} do
      # Record some patterns
      :ok = Hub.record_pattern(hub, :test_pattern, %{feature_a: 1}, confidence: 0.8)
      :ok = Hub.record_pattern(hub, :test_pattern, %{feature_a: 1, feature_b: 2}, confidence: 0.9)

      Process.sleep(20)

      {:ok, patterns} = Hub.find_patterns(hub, :test_pattern, %{feature_a: 1})
      assert is_list(patterns)
    end

    test "respects min_confidence filter", %{hub: hub} do
      :ok = Hub.record_pattern(hub, :confidence_test, %{x: 1}, confidence: 0.3)
      :ok = Hub.record_pattern(hub, :confidence_test, %{x: 1}, confidence: 0.9)

      Process.sleep(20)

      {:ok, high_confidence} = Hub.find_patterns(hub, :confidence_test, %{}, min_confidence: 0.8)
      assert Enum.all?(high_confidence, fn p -> p.confidence >= 0.8 end)
    end
  end

  describe "pause_propagation/1 and resume_propagation/1" do
    test "pauses and resumes propagation", %{hub: hub} do
      assert :ok = Hub.pause_propagation(hub)

      status = Hub.status(hub)
      assert status.propagation_paused == true

      assert :ok = Hub.resume_propagation(hub)

      status = Hub.status(hub)
      assert status.propagation_paused == false
    end
  end

  describe "isolate_domain/2 and reconnect_domain/2" do
    test "isolates and reconnects domain", %{hub: hub} do
      assert :ok = Hub.isolate_domain(hub, :osint_sources)

      status = Hub.status(hub)
      assert :osint_sources in status.isolated_domains

      assert :ok = Hub.reconnect_domain(hub, :osint_sources)

      status = Hub.status(hub)
      refute :osint_sources in status.isolated_domains
    end
  end

  describe "pubsub_topics/0" do
    test "returns topic map" do
      topics = Hub.pubsub_topics()

      assert Map.has_key?(topics, :global)
      assert Map.has_key?(topics, :osint)
      assert Map.has_key?(topics, :hub)
    end
  end

  describe "domain_categories/0" do
    test "returns domain category map" do
      categories = Hub.domain_categories()

      assert Map.has_key?(categories, :osint)
      assert Map.has_key?(categories, :core)
      assert Map.has_key?(categories, :evolution)

      assert :osint_sources in categories.osint
      assert :bifurcation in categories.core
    end
  end

  describe "all_domains/0" do
    test "returns all domain atoms" do
      domains = Hub.all_domains()

      assert is_list(domains)
      assert :osint_sources in domains
      assert :bifurcation in domains
      assert :blackboard in domains
    end
  end

  describe "stop/1" do
    test "stops the hub cleanly" do
      {:ok, hub} = Hub.start_link(pubsub: nil, auto_start_router: false)
      assert Process.alive?(hub)

      :ok = Hub.stop(hub)
      refute Process.alive?(hub)
    end
  end

  describe "pattern learning integration" do
    test "learns from pattern_learned signals", %{hub: hub} do
      initial_learning = Hub.learning_state(hub)

      signal = Signal.new(:pattern_learned, :bifurcation, %{
        pattern_type: :drift_detection,
        pattern_data: %{feature: "value"},
        confidence: 0.85
      })

      :ok = Hub.process_signal(hub, signal)

      # Give time for processing
      Process.sleep(20)

      final_learning = Hub.learning_state(hub)
      assert final_learning.patterns_learned > initial_learning.patterns_learned
    end
  end

  describe "health check scheduling" do
    test "health check triggers and updates state" do
      {:ok, hub} = Hub.start_link(
        pubsub: nil,
        auto_start_router: false,
        health_check_interval: 50
      )

      # Wait for health check to run
      Process.sleep(100)

      health = Hub.network_health(hub)
      assert health.overall in [:healthy, :degraded, :unhealthy, :critical, :unknown]

      Hub.stop(hub)
    end
  end
end
