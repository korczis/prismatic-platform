defmodule PrismaticCore.Mycelial.SignalRouterTest do
  @moduledoc """
  Tests for PrismaticCore.Mycelial.SignalRouter module.

  Validates signal routing, subscription management, and deduplication.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Mycelial.{Signal, SignalRouter}

  setup do
    # Start router without PubSub for testing
    {:ok, router} = SignalRouter.start_link(pubsub: nil)
    %{router: router}
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      {:ok, router} = SignalRouter.start_link()
      assert Process.alive?(router)
      SignalRouter.stop(router)
    end

    test "starts with custom name" do
      {:ok, router} = SignalRouter.start_link(name: :test_router)
      assert Process.whereis(:test_router) != nil
      SignalRouter.stop(router)
    end
  end

  describe "route/3" do
    test "routes a valid signal", %{router: router} do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      assert :ok = SignalRouter.route(router, signal)
    end

    test "rejects duplicate signal", %{router: router} do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})

      assert :ok = SignalRouter.route(router, signal)
      assert {:error, :duplicate_signal} = SignalRouter.route(router, signal)
    end

    test "allows routing with skip_dedup", %{router: router} do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})

      assert :ok = SignalRouter.route(router, signal)
      assert :ok = SignalRouter.route(router, signal, skip_dedup: true)
    end

    test "rejects expired signal", %{router: router} do
      signal = Signal.new(:drift_detected, :osint_sources, %{}, ttl: 1)
      Process.sleep(5)

      assert {:error, :signal_expired} = SignalRouter.route(router, signal)
    end

    test "rejects signal that exceeded max hops", %{router: router} do
      signal = Signal.new(:drift_detected, :osint_sources, %{}, max_hops: 0)

      assert {:error, :max_hops_exceeded} = SignalRouter.route(router, signal)
    end
  end

  describe "route_async/3" do
    test "routes asynchronously", %{router: router} do
      signal = Signal.new(:drift_detected, :osint_sources, %{adapter: :ares})
      assert :ok = SignalRouter.route_async(router, signal)

      # Give time for async processing
      Process.sleep(10)

      stats = SignalRouter.stats(router)
      assert stats.signals_routed >= 1
    end
  end

  describe "subscribe/3 and unsubscribe/3" do
    test "subscribes domain to signal type", %{router: router} do
      assert :ok = SignalRouter.subscribe(router, :drift_detected, :my_domain)

      stats = SignalRouter.stats(router)
      assert stats.subscriptions_count >= 1
    end

    test "unsubscribes domain from signal type", %{router: router} do
      :ok = SignalRouter.subscribe(router, :drift_detected, :my_domain)
      :ok = SignalRouter.unsubscribe(router, :drift_detected, :my_domain)

      # Should be able to unsubscribe without error
      assert :ok = SignalRouter.unsubscribe(router, :drift_detected, :my_domain)
    end
  end

  describe "add_route/3" do
    test "adds custom routing rule", %{router: router} do
      route = %{target_domain: :custom_domain, topic: "mycelial:custom:topic"}
      assert :ok = SignalRouter.add_route(router, :drift_detected, route)

      routes = SignalRouter.get_routes(router)
      assert not Enum.empty?(routes[:drift_detected])
    end
  end

  describe "register_transformation/3" do
    test "registers transformation function", %{router: router} do
      transform = fn signal ->
        %{signal | payload: Map.put(signal.payload, :transformed, true)}
      end

      assert :ok = SignalRouter.register_transformation(router, :my_domain, transform)

      stats = SignalRouter.stats(router)
      assert stats.transformations_count >= 1
    end
  end

  describe "stats/1" do
    test "returns routing statistics", %{router: router} do
      # Route a signal
      signal = Signal.new(:drift_detected, :osint_sources, %{})
      :ok = SignalRouter.route(router, signal)

      stats = SignalRouter.stats(router)

      assert is_integer(stats.signals_routed)
      assert is_integer(stats.deliveries)
      assert is_integer(stats.routing_rules_count)
      assert is_integer(stats.subscriptions_count)
      assert is_integer(stats.dedup_cache_size)
    end

    test "tracks signal count correctly", %{router: router} do
      initial_stats = SignalRouter.stats(router)

      signal1 = Signal.new(:drift_detected, :osint_sources, %{id: 1})
      signal2 = Signal.new(:pattern_learned, :bifurcation, %{id: 2})

      :ok = SignalRouter.route(router, signal1)
      :ok = SignalRouter.route(router, signal2)

      final_stats = SignalRouter.stats(router)

      assert final_stats.signals_routed == initial_stats.signals_routed + 2
    end
  end

  describe "get_routes/1" do
    test "returns default routing rules", %{router: router} do
      routes = SignalRouter.get_routes(router)

      assert is_map(routes)
      assert Map.has_key?(routes, :drift_detected)
      assert Map.has_key?(routes, :pattern_learned)
      assert Map.has_key?(routes, :consensus_reached)
    end
  end

  describe "routing rules" do
    test "drift_detected routes to bifurcation and blackboard", %{router: router} do
      routes = SignalRouter.get_routes(router)
      drift_routes = routes[:drift_detected]

      target_domains = Enum.map(drift_routes, & &1.target_domain)
      assert :bifurcation in target_domains
      assert :blackboard in target_domains
    end

    test "pattern_learned routes to all_osint and algorithms", %{router: router} do
      routes = SignalRouter.get_routes(router)
      pattern_routes = routes[:pattern_learned]

      target_domains = Enum.map(pattern_routes, & &1.target_domain)
      assert :all_osint in target_domains
      assert :algorithms in target_domains
    end

    test "health_changed routes to hub", %{router: router} do
      routes = SignalRouter.get_routes(router)
      health_routes = routes[:health_changed]

      target_domains = Enum.map(health_routes, & &1.target_domain)
      assert :hub in target_domains
    end
  end

  describe "deduplication" do
    test "caches signal hashes", %{router: router} do
      signal = Signal.new(:drift_detected, :osint_sources, %{unique: :value})
      :ok = SignalRouter.route(router, signal)

      stats = SignalRouter.stats(router)
      assert stats.dedup_cache_size >= 1
    end

    test "different signals have different hashes", %{router: router} do
      signal1 = Signal.new(:drift_detected, :osint_sources, %{id: 1})
      signal2 = Signal.new(:drift_detected, :osint_sources, %{id: 2})

      :ok = SignalRouter.route(router, signal1)
      :ok = SignalRouter.route(router, signal2)

      stats = SignalRouter.stats(router)
      assert stats.dedup_cache_size >= 2
    end
  end

  describe "stop/1" do
    test "stops the router cleanly" do
      {:ok, router} = SignalRouter.start_link()
      assert Process.alive?(router)

      :ok = SignalRouter.stop(router)
      refute Process.alive?(router)
    end
  end
end
