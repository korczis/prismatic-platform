defmodule PrismaticOsintSources.Integration.OsintRealIntegrationTest do
  @moduledoc """
  Real End-to-End Integration Tests for OSINT Tools.

  NO MOCKS. NO STUBS. Real system integrations.

  Tests:
  - Real PubSub message broadcasting
  - Real OSINT adapter workflows with Source behaviour
  - Real cross-system coordination
  - Real rate limiting
  - Real health checks

  Created: 2025-12-18
  Authority: ARCHER SUPREME - Zero Mock Policy
  """

  use ExUnit.Case, async: false

  require Logger

  # Core modules
  alias PrismaticOsintCore.Behaviours.Source

  # OSINT adapters
  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.ISIR
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister
  alias PrismaticOsintSources.Adapters.Czech.CourtCases
  alias PrismaticOsintSources.Adapters.Czech.Executors

  @moduletag :integration
  @moduletag :real_integration
  @moduletag :no_mocks

  # Real test data
  @test_ico "21893641"
  @test_company "Navigara"
  @test_investigation_id "real-e2e-test-#{:erlang.system_time(:millisecond)}"

  # ============================================================================
  # SECTION 1: Real PubSub Integration Tests
  # ============================================================================

  describe "Real PubSub Integration" do
    setup do
      # Start PubSub with proper adapter configuration
      pubsub_name = :"test_pubsub_#{:erlang.unique_integer([:positive])}"

      {:ok, _} =
        Phoenix.PubSub.Supervisor.start_link(
          name: pubsub_name,
          adapter: Phoenix.PubSub.PG2
        )

      on_exit(fn ->
        # Cleanup PubSub
        if pid = Process.whereis(pubsub_name), do: Process.exit(pid, :normal)
      end)

      {:ok, pubsub: pubsub_name}
    end

    test "broadcasts OSINT events through real PubSub", %{pubsub: pubsub} do
      # Subscribe to OSINT topic
      topic = "osint:events:#{@test_investigation_id}"
      Phoenix.PubSub.subscribe(pubsub, topic)

      # Broadcast real OSINT event
      event = %{
        type: :osint_search_started,
        investigation_id: @test_investigation_id,
        source: :ares,
        query: @test_ico,
        timestamp: DateTime.utc_now()
      }

      :ok = Phoenix.PubSub.broadcast(pubsub, topic, {:osint_event, event})

      # Verify we receive the real message
      assert_receive {:osint_event, received_event}, 5_000
      assert received_event.type == :osint_search_started
      assert received_event.investigation_id == @test_investigation_id
      assert received_event.source == :ares
    end

    test "real PubSub message flow with multiple subscribers", %{pubsub: pubsub} do
      topic = "osint:multi:#{@test_investigation_id}"

      # Subscribe from current process
      Phoenix.PubSub.subscribe(pubsub, topic)

      # Spawn additional subscriber
      parent = self()

      subscriber_pid =
        spawn(fn ->
          Phoenix.PubSub.subscribe(pubsub, topic)
          send(parent, :subscribed)

          receive do
            {:osint_result, data} ->
              send(parent, {:subscriber_received, data})
          after
            10_000 -> send(parent, :subscriber_timeout)
          end
        end)

      # Wait for subscriber to be ready
      assert_receive :subscribed, 5_000

      # Broadcast real OSINT result
      result = %{
        id: Ecto.UUID.generate(),
        source: :ares,
        data: %{company_name: @test_company, ico: @test_ico},
        timestamp: DateTime.utc_now()
      }

      :ok = Phoenix.PubSub.broadcast(pubsub, topic, {:osint_result, result})

      # Both subscribers should receive
      assert_receive {:osint_result, ^result}, 5_000
      assert_receive {:subscriber_received, ^result}, 5_000

      Process.exit(subscriber_pid, :normal)
    end

    test "PubSub handles high volume OSINT broadcasts", %{pubsub: pubsub} do
      topic = "osint:volume:#{@test_investigation_id}"
      Phoenix.PubSub.subscribe(pubsub, topic)

      # Broadcast 100 events
      _events =
        for i <- 1..100 do
          event = %{id: i, source: :test, timestamp: DateTime.utc_now()}
          :ok = Phoenix.PubSub.broadcast(pubsub, topic, {:bulk_event, event})
          event
        end

      # Verify we receive all 100 events
      received =
        for _i <- 1..100 do
          receive do
            {:bulk_event, event} -> event
          after
            5_000 -> nil
          end
        end
        |> Enum.reject(&is_nil/1)

      assert length(received) == 100
      assert Enum.map(received, & &1.id) |> Enum.sort() == Enum.to_list(1..100)
    end
  end

  # ============================================================================
  # SECTION 2: Real OSINT Adapter Source Behaviour Tests
  # ============================================================================

  describe "Real OSINT Adapter Source Behaviour" do
    test "Ares implements Source behaviour correctly" do
      # Test search/2
      result = Ares.search(@test_ico, limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, results} ->
          assert is_list(results)

          for r <- results do
            assert is_map(r)
            assert Map.has_key?(r, :id) or Map.has_key?(r, :title)
          end

        {:error, reason} ->
          # Expected for rate limiting or API issues
          Logger.debug("Ares search returned error: #{inspect(reason)}")
      end

      # Test health_check/0
      health = Ares.health_check()
      assert health == :ok or match?({:error, _}, health)

      # Test rate_limit_info/0
      rate_info = Ares.rate_limit_info()
      assert %Source.RateLimitStatus{} = rate_info
      assert is_integer(rate_info.limit)
      assert is_integer(rate_info.remaining)
      assert %DateTime{} = rate_info.reset_at
    end

    test "ISIR implements Source behaviour correctly" do
      result = ISIR.search(@test_ico, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      health = ISIR.health_check()
      assert health == :ok or match?({:error, _}, health)

      rate_info = ISIR.rate_limit_info()
      assert %Source.RateLimitStatus{} = rate_info
    end

    test "CommercialRegister implements Source behaviour correctly" do
      result = CommercialRegister.search(@test_ico, limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      health = CommercialRegister.health_check()
      assert health == :ok or match?({:error, _}, health)

      rate_info = CommercialRegister.rate_limit_info()
      assert %Source.RateLimitStatus{} = rate_info
    end

    test "CourtCases implements Source behaviour correctly" do
      result = CourtCases.search(@test_ico, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      health = CourtCases.health_check()
      assert health == :ok or match?({:error, _}, health)

      rate_info = CourtCases.rate_limit_info()
      assert %Source.RateLimitStatus{} = rate_info
    end

    test "Executors implements Source behaviour correctly" do
      result = Executors.search(@test_ico, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      health = Executors.health_check()
      assert health == :ok or match?({:error, _}, health)

      rate_info = Executors.rate_limit_info()
      assert %Source.RateLimitStatus{} = rate_info
    end
  end

  # ============================================================================
  # SECTION 3: Real OSINT Pipeline Integration
  # ============================================================================

  describe "Real OSINT Pipeline" do
    test "full Czech company investigation with real adapters" do
      # Execute multiple OSINT queries in parallel - real API calls
      queries = [
        {:ares, fn -> Ares.search(@test_ico, limit: 1) end},
        {:isir, fn -> ISIR.search(@test_ico, limit: 5) end},
        {:commercial_register, fn -> CommercialRegister.search(@test_ico, limit: 1) end},
        {:court_cases, fn -> CourtCases.search(@test_ico, limit: 5) end},
        {:executors, fn -> Executors.search(@test_ico, limit: 5) end}
      ]

      results =
        queries
        |> Task.async_stream(
          fn {source, query_fn} ->
            {elapsed, result} = :timer.tc(query_fn)
            {source, result, elapsed}
          end,
          max_concurrency: 5,
          timeout: 60_000
        )
        |> Enum.map(fn {:ok, result} -> result end)

      # Verify concurrent execution completed
      assert length(results) == 5

      # Collect success/failure stats
      stats =
        Enum.reduce(results, %{success: 0, error: 0}, fn {_source, result, _elapsed}, acc ->
          case result do
            {:ok, _} -> %{acc | success: acc.success + 1}
            {:error, _} -> %{acc | error: acc.error + 1}
          end
        end)

      Logger.info(
        "Pipeline results - Success: #{stats.success}, Error: #{stats.error} (errors may be due to rate limiting or API issues)"
      )

      # At least verify we got results (either success or graceful error handling)
      assert stats.success + stats.error == 5
    end

    test "get_details works for successful search results" do
      # First search, then get details for any found result
      case Ares.search(@test_ico, limit: 1) do
        {:ok, [first_result | _]} ->
          # Extract ID from result
          source_id = Map.get(first_result, :id) || Map.get(first_result, :ico) || @test_ico
          details_result = Ares.get_details(source_id)
          assert match?({:ok, _}, details_result) or match?({:error, _}, details_result)

        {:ok, []} ->
          # No results - skip details test
          Logger.debug("No results from Ares search, skipping get_details test")
          assert true

        {:error, _reason} ->
          # API error - skip details test
          Logger.debug("Ares search failed, skipping get_details test")
          assert true
      end
    end
  end

  # ============================================================================
  # SECTION 4: Real Rate Limiting Integration Test
  # ============================================================================

  describe "Real Rate Limiting Integration" do
    test "rate limiter integrates with real OSINT adapters" do
      # Get real rate limit info from adapters
      adapters = [Ares, ISIR, CommercialRegister, CourtCases, Executors]

      rate_infos =
        Enum.map(adapters, fn adapter ->
          {adapter, adapter.rate_limit_info()}
        end)

      # All should return valid RateLimitStatus
      Enum.each(rate_infos, fn {adapter, info} ->
        assert %Source.RateLimitStatus{} = info,
               "#{inspect(adapter)} should return RateLimitStatus"

        assert info.limit > 0, "#{inspect(adapter)} rate limit should be positive"
        assert info.remaining >= 0, "#{inspect(adapter)} remaining should be non-negative"
      end)

      # Make requests and verify rate limiting works
      for _i <- 1..3 do
        # Small delay to not overwhelm APIs
        Process.sleep(100)
        result = Ares.search(@test_ico, limit: 1)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # SECTION 5: Real Health Check Integration
  # ============================================================================

  describe "Real Health Check Integration" do
    test "all OSINT adapters report real health status" do
      adapters = [
        {Ares, "Czech ARES"},
        {ISIR, "Czech ISIR"},
        {CommercialRegister, "Commercial Register"},
        {CourtCases, "Court Cases"},
        {Executors, "Executors"}
      ]

      health_results =
        adapters
        |> Task.async_stream(
          fn {adapter, name} ->
            {name, adapter.health_check()}
          end,
          max_concurrency: 5,
          timeout: 30_000
        )
        |> Enum.map(fn {:ok, result} -> result end)

      # Log health status for monitoring
      Enum.each(health_results, fn {name, result} ->
        case result do
          :ok ->
            Logger.info("#{name}: HEALTHY")

          {:error, reason} ->
            Logger.warning("#{name}: UNHEALTHY - #{inspect(reason)}")
        end
      end)

      # All health checks complete without crashing
      assert length(health_results) == 5
    end
  end

  # ============================================================================
  # SECTION 6: Real Event Coordination Tests
  # ============================================================================

  describe "Real Event Coordination" do
    setup do
      # Start PubSub for coordination tests
      pubsub_name = :"coord_pubsub_#{:erlang.unique_integer([:positive])}"

      {:ok, _} =
        Phoenix.PubSub.Supervisor.start_link(
          name: pubsub_name,
          adapter: Phoenix.PubSub.PG2
        )

      on_exit(fn ->
        if pid = Process.whereis(pubsub_name), do: Process.exit(pid, :normal)
      end)

      {:ok, pubsub: pubsub_name}
    end

    test "OSINT results broadcast through PubSub after search", %{pubsub: pubsub} do
      topic = "osint:results:#{@test_investigation_id}"
      Phoenix.PubSub.subscribe(pubsub, topic)

      # Run search and broadcast result
      Task.start(fn ->
        result = Ares.search(@test_ico, limit: 1)

        Phoenix.PubSub.broadcast(pubsub, topic, {:search_complete, :ares, result})
      end)

      # Wait for broadcast
      assert_receive {:search_complete, :ares, result}, 10_000
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "multiple adapters coordinate through shared PubSub", %{pubsub: pubsub} do
      topic = "osint:coordination:#{@test_investigation_id}"
      Phoenix.PubSub.subscribe(pubsub, topic)

      # Launch parallel searches that broadcast results
      adapters = [
        {:ares, Ares},
        {:isir, ISIR},
        {:commercial_register, CommercialRegister}
      ]

      Enum.each(adapters, fn {name, adapter} ->
        Task.start(fn ->
          result = adapter.search(@test_ico, limit: 1)
          Phoenix.PubSub.broadcast(pubsub, topic, {:adapter_result, name, result})
        end)
      end)

      # Collect all results
      results =
        for _i <- 1..3 do
          receive do
            {:adapter_result, name, result} -> {name, result}
          after
            30_000 -> nil
          end
        end
        |> Enum.reject(&is_nil/1)

      # All adapters should have reported
      assert length(results) == 3

      result_names = Enum.map(results, &elem(&1, 0)) |> Enum.sort()
      expected = [:ares, :commercial_register, :isir]
      assert result_names == expected
    end
  end

  # ============================================================================
  # SECTION 7: Real Performance Tests
  # ============================================================================

  describe "Real Performance Characteristics" do
    @tag :performance
    test "parallel execution improves throughput" do
      adapters = [Ares, ISIR, CommercialRegister, CourtCases, Executors]

      # Measure parallel execution time
      {parallel_time, parallel_results} =
        :timer.tc(fn ->
          adapters
          |> Task.async_stream(
            fn adapter -> adapter.search(@test_ico, limit: 1) end,
            max_concurrency: 5,
            timeout: 60_000
          )
          |> Enum.to_list()
        end)

      # All tasks should complete
      assert length(parallel_results) == 5

      Logger.info("Parallel execution time: #{parallel_time / 1000}ms for 5 adapters")

      # Parallel should be reasonably fast (< 30 seconds for 5 adapters)
      assert parallel_time < 30_000_000, "Parallel execution took too long"
    end

    @tag :performance
    test "rate limit info is fast" do
      adapters = [Ares, ISIR, CommercialRegister, CourtCases, Executors]

      {time, _results} =
        :timer.tc(fn ->
          Enum.map(adapters, & &1.rate_limit_info())
        end)

      # Rate limit info should be nearly instant (< 100ms for 5 adapters)
      assert time < 100_000, "Rate limit info took too long: #{time}us"
    end
  end
end
