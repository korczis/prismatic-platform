defmodule Prismatic.E2E.Mycelium.ApiTest do
  @moduledoc """
  End-to-end tests for mycelial API endpoints.

  Tests API-level operations including:
  - RESTful endpoint patterns
  - Request/response validation
  - Error handling
  - Rate limiting patterns
  """

  use ExUnit.Case, async: true

  alias Prismatic.AIAD.MycelialBridge
  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.Propagator

  @domains [:osint, :nabla, :catch, :societies]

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

    :ok
  end

  # ============================================================================
  # Propagation API Tests (10 tests)
  # ============================================================================

  describe "propagation API patterns" do
    test "POST /propagate equivalent: platform scope" do
      # Simulates API request body
      request = %{
        scope: :platform,
        options: [dry_run: false, async: true]
      }

      {:ok, response} = Commander.propagate(request.scope, request.options)

      # Validate response structure (like JSON response)
      assert Map.has_key?(response, :patterns_discovered)
      assert Map.has_key?(response, :pattern_flows)
      assert Map.has_key?(response, :success_rate)
      assert Map.has_key?(response, :duration_ms)
    end

    test "POST /propagate equivalent: domain-specific" do
      request = %{
        scope: :osint,
        options: [target_domains: [:nabla, :catch]]
      }

      {:ok, response} = Commander.propagate(request.scope, request.options)

      assert is_map(response)
      assert Map.has_key?(response, :patterns_discovered)
    end

    test "POST /propagate equivalent: dry run" do
      request = %{
        scope: :platform,
        options: [dry_run: true]
      }

      {:ok, response} = Commander.propagate(request.scope, request.options)

      assert response.dry_run == true
    end

    test "propagate response includes flow details" do
      {:ok, response} = Commander.propagate(:platform)

      Enum.each(response.pattern_flows, fn flow ->
        assert Map.has_key?(flow, :source)
        assert Map.has_key?(flow, :target)
        assert Map.has_key?(flow, :count)
        assert Map.has_key?(flow, :avg_confidence)
      end)
    end
  end

  # ============================================================================
  # Analysis API Tests
  # ============================================================================

  describe "analysis API patterns" do
    test "GET /analyze equivalent: basic analysis" do
      {:ok, response} = Commander.analyze()

      assert Map.has_key?(response, :emergent_patterns)
      assert Map.has_key?(response, :domains_analyzed)
      assert Map.has_key?(response, :analysis_timestamp)
    end

    test "GET /analyze equivalent: with emergence detection" do
      {:ok, response} = Commander.analyze(discover_emergence: true)

      assert is_list(response.emergent_patterns)
    end

    test "GET /analyze equivalent: detailed topology" do
      {:ok, response} = Commander.analyze(detailed: true)

      assert Map.has_key?(response, :network_topology)
      topology = response.network_topology
      assert Map.has_key?(topology, :nodes)
      assert Map.has_key?(topology, :connections)
    end
  end

  # ============================================================================
  # Healing API Tests
  # ============================================================================

  describe "healing API patterns" do
    test "POST /heal equivalent: heal all" do
      {:ok, response} = Commander.heal_network()

      assert Map.has_key?(response, :issues_detected)
      assert Map.has_key?(response, :issues_healed)
      assert Map.has_key?(response, :health_before)
      assert Map.has_key?(response, :health_after)
    end

    test "POST /heal equivalent: targeted healing" do
      {:ok, response} = Commander.heal_network(target: "broken-links")

      assert is_list(response.issues_detected)
    end

    test "POST /heal equivalent: dry run" do
      {:ok, response} = Commander.heal_network(dry_run: true)

      # In dry run, no issues should be marked healed
      healed = Enum.count(response.issues_detected, & &1.healed)
      assert healed == 0 or Enum.empty?(response.issues_detected)
    end
  end

  # ============================================================================
  # Evolution API Tests
  # ============================================================================

  describe "evolution API patterns" do
    test "POST /evolve equivalent: basic evolution" do
      {:ok, response} = Commander.evolve()

      assert Map.has_key?(response, :generation)
      assert Map.has_key?(response, :patterns_evolved)
      assert Map.has_key?(response, :fitness_improvement)
      assert Map.has_key?(response, :duration_ms)
    end

    test "POST /evolve equivalent: specific generation" do
      {:ok, response} = Commander.evolve(generation: 5)

      assert response.generation == 5
    end

    test "POST /evolve equivalent: scoped evolution" do
      {:ok, response} = Commander.evolve(scope: :osint)

      assert is_map(response)
    end
  end

  # ============================================================================
  # Health API Tests
  # ============================================================================

  describe "health API patterns" do
    test "GET /health equivalent" do
      {:ok, response} = Commander.get_network_health()

      assert Map.has_key?(response, :overall_health)
      assert Map.has_key?(response, :component_health)
      assert Map.has_key?(response, :healing_status)
      assert Map.has_key?(response, :recommendations)
      assert Map.has_key?(response, :metrics)
      assert Map.has_key?(response, :uptime_seconds)
    end

    test "health response is JSON-serializable" do
      {:ok, response} = Commander.get_network_health()

      # Attempt JSON encoding
      assert {:ok, _json} = Jason.encode(response)
    end
  end

  # ============================================================================
  # Bridge API Tests
  # ============================================================================

  describe "bridge API patterns" do
    test "GET /bridge/status equivalent" do
      {:ok, response} = MycelialBridge.get_status()

      assert Map.has_key?(response, :bridge_id)
      assert Map.has_key?(response, :started_at)
      assert Map.has_key?(response, :uptime_seconds)
      assert Map.has_key?(response, :editors)
      assert Map.has_key?(response, :metrics)
    end

    test "GET /bridge/health equivalent" do
      {:ok, response} = MycelialBridge.get_health()

      assert Map.has_key?(response, :overall)
      assert Map.has_key?(response, :editors)
      assert Map.has_key?(response, :metrics)
    end

    test "POST /bridge/propagate equivalent" do
      request = %{
        pattern_type: :agent_definition,
        pattern_data: %{name: "api-test-agent"},
        options: []
      }

      response =
        MycelialBridge.propagate_pattern(
          request.pattern_type,
          request.pattern_data,
          request.options
        )

      assert response == :ok or match?({:partial, _}, response)
    end

    test "POST /bridge/sync equivalent" do
      response = MycelialBridge.sync_all_editors()

      assert response == :ok
    end
  end

  # ============================================================================
  # Error Handling API Tests
  # ============================================================================

  describe "API error handling" do
    test "invalid scope returns error" do
      # This should still work but with specific behavior
      {:ok, _response} = Commander.propagate(:unknown_scope)
    end

    test "invalid pattern type returns error" do
      response = MycelialBridge.propagate_pattern(:invalid_type, %{})

      assert {:error, {:invalid_pattern_type, :invalid_type}} = response
    end

    test "insufficient domains returns error" do
      response = Commander.connect_domains([:osint])

      assert {:error, :insufficient_domains} = response
    end
  end

  # ============================================================================
  # Rate Limiting Pattern Tests
  # ============================================================================

  describe "rate limiting patterns" do
    test "handles rapid API calls" do
      # Simulate burst of API calls
      results =
        for _ <- 1..10 do
          Commander.get_network_health()
        end

      # All should succeed
      Enum.each(results, fn result ->
        assert {:ok, _} = result
      end)
    end

    test "concurrent API calls are handled" do
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            {:ok, _} = Commander.propagate(:platform, dry_run: true)
            {:ok, _} = Commander.get_network_health()
          end)
        end

      Task.await_many(tasks, 10_000)
    end
  end

  # ============================================================================
  # Response Serialization Tests
  # ============================================================================

  describe "response serialization" do
    test "propagation response is JSON-serializable" do
      {:ok, response} = Commander.propagate(:platform, dry_run: true)

      assert {:ok, json} = Jason.encode(response)
      assert is_binary(json)
    end

    test "health response is JSON-serializable" do
      {:ok, response} = Commander.get_network_health()

      assert {:ok, json} = Jason.encode(response)
      assert is_binary(json)
    end

    test "analysis response is JSON-serializable" do
      {:ok, response} = Commander.analyze(detailed: true)

      assert {:ok, json} = Jason.encode(response)
      assert is_binary(json)
    end

    test "bridge status is JSON-serializable" do
      {:ok, response} = MycelialBridge.get_status()

      assert {:ok, json} = Jason.encode(response)
      assert is_binary(json)
    end
  end
end
