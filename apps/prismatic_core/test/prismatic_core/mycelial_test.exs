defmodule PrismaticCore.MycelialTest do
  @moduledoc """
  Integration tests for PrismaticCore.Mycelial facade module.

  Validates the unified API for mycelial network operations.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Mycelial

  setup do
    {:ok, hub} = Mycelial.start_hub(pubsub: nil, auto_start_router: true)
    %{hub: hub}
  end

  describe "signal/4" do
    test "creates a valid signal" do
      signal = Mycelial.signal(:drift_detected, :osint_sources, %{adapter: :ares})

      assert signal.type == :drift_detected
      assert signal.source_domain == :osint_sources
      assert signal.payload == %{adapter: :ares}
    end
  end

  describe "start_hub/1 and stop_hub/1" do
    test "starts and stops hub" do
      {:ok, hub} = Mycelial.start_hub(pubsub: nil, auto_start_router: false)
      assert Process.alive?(hub)

      :ok = Mycelial.stop_hub(hub)
      refute Process.alive?(hub)
    end
  end

  describe "status/1" do
    test "returns hub status", %{hub: hub} do
      status = Mycelial.status(hub)

      assert is_integer(status.domains_registered)
      assert is_map(status.health)
      assert is_map(status.learning)
    end
  end

  describe "health/1" do
    test "returns network health", %{hub: hub} do
      health = Mycelial.health(hub)

      assert health.overall in [:healthy, :degraded, :unhealthy, :critical, :unknown]
      assert is_float(health.score)
    end
  end

  describe "emit/3" do
    test "emits a signal through the hub", %{hub: hub} do
      signal = Mycelial.signal(:drift_detected, :osint_sources, %{adapter: :ares})
      assert :ok = Mycelial.emit(hub, signal)
    end
  end

  describe "emit_async/3" do
    test "emits signal asynchronously", %{hub: hub} do
      signal = Mycelial.signal(:drift_detected, :osint_sources, %{adapter: :ares})
      assert :ok = Mycelial.emit_async(hub, signal)
    end
  end

  describe "send_signal/5" do
    test "creates and emits signal in one call", %{hub: hub} do
      assert :ok = Mycelial.send_signal(hub, :drift_detected, :osint_sources, %{adapter: :ares})
    end
  end

  describe "register_domain/4 and unregister_domain/2" do
    test "registers and unregisters domain", %{hub: hub} do
      assert :ok = Mycelial.register_domain(hub, :test_domain)
      {:ok, health} = Mycelial.domain_health(hub, :test_domain)
      assert health.status == :unknown

      assert :ok = Mycelial.unregister_domain(hub, :test_domain)
      assert {:error, :not_found} = Mycelial.domain_health(hub, :test_domain)
    end
  end

  describe "all_domains/0" do
    test "returns all domain atoms" do
      domains = Mycelial.all_domains()

      assert is_list(domains)
      assert :osint_sources in domains
      assert :bifurcation in domains
    end
  end

  describe "domain_categories/0" do
    test "returns domain categories" do
      categories = Mycelial.domain_categories()

      assert Map.has_key?(categories, :osint)
      assert Map.has_key?(categories, :core)
    end
  end

  describe "learning_state/1" do
    test "returns learning state", %{hub: hub} do
      learning = Mycelial.learning_state(hub)

      assert Map.has_key?(learning, :patterns_learned)
      assert Map.has_key?(learning, :confidence_avg)
    end
  end

  describe "record_pattern/4 and find_patterns/4" do
    test "records and finds patterns", %{hub: hub} do
      :ok = Mycelial.record_pattern(hub, :test_type, %{feature: "value"}, confidence: 0.9)

      # Give async operation time to complete
      Process.sleep(20)

      {:ok, patterns} = Mycelial.find_patterns(hub, :test_type, %{feature: "value"})
      assert is_list(patterns)
    end
  end

  describe "pause/1 and resume/1" do
    test "pauses and resumes propagation", %{hub: hub} do
      assert :ok = Mycelial.pause(hub)

      signal = Mycelial.signal(:drift_detected, :osint_sources, %{})
      assert {:error, :propagation_paused} = Mycelial.emit(hub, signal)

      assert :ok = Mycelial.resume(hub)
      assert :ok = Mycelial.emit(hub, signal)
    end
  end

  describe "isolate/2 and reconnect/2" do
    test "isolates and reconnects domain", %{hub: hub} do
      assert :ok = Mycelial.isolate(hub, :osint_sources)

      signal = Mycelial.signal(:drift_detected, :osint_sources, %{})
      assert {:error, :domain_isolated} = Mycelial.emit(hub, signal)

      assert :ok = Mycelial.reconnect(hub, :osint_sources)
      assert :ok = Mycelial.emit(hub, signal)
    end
  end

  describe "signal_types/0" do
    test "returns valid signal types" do
      types = Mycelial.signal_types()

      assert :drift_detected in types
      assert :pattern_learned in types
      assert :consensus_reached in types
    end
  end

  describe "pubsub_topics/0" do
    test "returns pubsub topics" do
      topics = Mycelial.pubsub_topics()

      assert Map.has_key?(topics, :global)
      assert Map.has_key?(topics, :hub)
    end
  end

  describe "validate_signal/1" do
    test "validates correct signal" do
      signal = Mycelial.signal(:drift_detected, :osint_sources, %{})
      assert {:ok, ^signal} = Mycelial.validate_signal(signal)
    end
  end

  describe "router operations" do
    test "starts standalone router" do
      {:ok, router} = Mycelial.start_router(pubsub: nil)
      assert Process.alive?(router)

      stats = Mycelial.router_stats(router)
      assert is_integer(stats.signals_routed)

      GenServer.stop(router)
    end

    test "routes signal directly" do
      {:ok, router} = Mycelial.start_router(pubsub: nil)

      signal = Mycelial.signal(:drift_detected, :osint_sources, %{})
      assert :ok = Mycelial.route(router, signal)

      GenServer.stop(router)
    end

    test "subscribes to signal type" do
      {:ok, router} = Mycelial.start_router(pubsub: nil)

      assert :ok = Mycelial.subscribe(router, :drift_detected, :my_handler)

      GenServer.stop(router)
    end
  end
end
