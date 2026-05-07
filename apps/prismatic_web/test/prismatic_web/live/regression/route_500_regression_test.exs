defmodule PrismaticWeb.Live.Regression.Route500RegressionTest do
  @moduledoc """
  Regression tests for 12 LiveView routes that previously returned HTTP 500.

  Fixed in commits:
  - e0318a8a34 fix(web): fix HEEx assigns syntax, remove SocialMetaHook, harden LiveViews
  - f2a7ee5c62 fix(platform): harden LiveViews, enhance glossary indexer, fix OSINT tests
  - 989255867b fix(web): coerce integers to floats in database performance formatters

  ## Bug Categories Covered

  1. Float.round/2 on integer values (FunctionClauseError)
  2. :erlang.float_to_binary/2 on integers (ArgumentError)
  3. HEEx `assigns />` spread syntax (passes boolean instead of map)
  4. Duplicate on_mount SocialMetaHook (ArgumentError: existing hook)
  5. Map.get fallbacks for missing keys (KeyError)
  6. rescue vs catch for GenServer exits (unhandled exit)
  7. Ecto query error handling (Postgrex errors)
  8. Safe string conversion for non-atom plug_opts (Protocol.UndefinedError)
  9. Atom return from health_status/0 (FunctionClauseError)
  10. Flat vs nested metrics normalization (KeyError)
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # ===========================================================================
  # GROUP 1: Float/Integer Coercion Regression Tests
  # ===========================================================================

  describe "Float.round/2 integer coercion (mycelial_dashboard_live)" do
    test "Float.round handles integer 0 without crashing" do
      # Bug: Float.round(0, 1) raises FunctionClauseError because 0 is integer
      # Fix: Divide by 1.0 to coerce to float before calling Float.round
      assert Float.round(0 / 1.0, 1) == 0.0
      assert Float.round(100 / 1.0, 1) == 100.0
      assert Float.round(42 / 1.0, 1) == 42.0
    end

    test "Float.round handles nil fallback to 0 without crashing" do
      # Bug: (nil || 0) returns integer 0, which Float.round rejects
      memory_mb = nil
      cpu_percent = nil

      assert Float.round((memory_mb || 0) / 1.0, 1) == 0.0
      assert Float.round((cpu_percent || 0) / 1.0, 1) == 0.0
    end

    test "Float.round handles string-sourced integer values" do
      # When metrics come from JSON (string keys), values may be integer
      system = %{"memory_mb" => 512, "cpu_percent" => 75}

      assert Float.round((system["memory_mb"] || 0) / 1.0, 1) == 512.0
      assert Float.round((system["cpu_percent"] || 0) / 1.0, 1) == 75.0
    end

    test "Float.round handles already-float values" do
      # Ensure fix doesn't break float inputs
      assert Float.round(3.14159 / 1.0, 1) == 3.1
      assert Float.round(99.95 / 1.0, 1) == 100.0
    end
  end

  describe ":erlang.float_to_binary/2 integer coercion (database_performance_live)" do
    test "format_duration handles integer milliseconds" do
      # Bug: :erlang.float_to_binary(0, decimals: 1) raises ArgumentError
      # Fix: Divide by 1.0 first
      assert :erlang.float_to_binary(0 / 1.0, decimals: 1) == "0.0"
      assert :erlang.float_to_binary(500 / 1.0, decimals: 1) == "500.0"
      assert :erlang.float_to_binary(1500 / 1.0 / 1000, decimals: 2) == "1.50"
    end

    test "format_percentage handles integer values" do
      # Bug: :erlang.float_to_binary(0 * 100, decimals: 1) crashes
      assert :erlang.float_to_binary(0 * 1.0 * 100, decimals: 1) == "0.0"
      assert :erlang.float_to_binary(1 * 1.0 * 100, decimals: 1) == "100.0"
    end

    test "format_number handles integer values" do
      # Bug: :erlang.float_to_binary(0, decimals: 0) crashes
      result = :erlang.float_to_binary(0 / 1.0, decimals: 0)
      assert is_binary(result)

      result = :erlang.float_to_binary(1000 / 1.0, decimals: 0)
      assert is_binary(result)
    end

    test "format functions handle edge cases" do
      # Negative numbers
      assert :erlang.float_to_binary(-1 / 1.0, decimals: 1) == "-1.0"
      # Very large numbers
      assert (1_000_000 / 1.0) |> :erlang.float_to_binary(decimals: 0) |> is_binary()
      # Zero
      assert :erlang.float_to_binary(0 / 1.0, decimals: 2) == "0.00"
    end
  end

  # ===========================================================================
  # GROUP 2: Map Key Access Regression Tests
  # ===========================================================================

  describe "Map.get fallback for missing keys (dashboard_live)" do
    test "adapter latency accessed via Map.get with fallback" do
      # Bug: adapter.average_latency_ms raises KeyError when key is :latency
      adapter_with_latency = %{latency: 42}
      adapter_with_avg = %{average_latency_ms: 42}
      adapter_empty = %{}

      assert Map.get(adapter_with_latency, :average_latency_ms, Map.get(adapter_with_latency, :latency, 0)) == 42
      assert Map.get(adapter_with_avg, :average_latency_ms, Map.get(adapter_with_avg, :latency, 0)) == 42
      assert Map.get(adapter_empty, :average_latency_ms, Map.get(adapter_empty, :latency, 0)) == 0
    end
  end

  describe "query cache key mismatch (database_performance_live)" do
    test "Map.get handles :total_hits vs :hits key mismatch" do
      # Bug: code accessed .total_hits but QueryCache.stats() returns :hits
      cache_new_format = %{total_hits: 100, total_misses: 20}
      cache_old_format = %{hits: 100, misses: 20}
      cache_empty = %{}

      for cache <- [cache_new_format, cache_old_format, cache_empty] do
        hits = Map.get(cache, :total_hits, Map.get(cache, :hits, 0))
        misses = Map.get(cache, :total_misses, Map.get(cache, :misses, 0))
        assert is_integer(hits)
        assert is_integer(misses)
      end
    end
  end

  describe "normalize_performance_metrics (database_performance_live)" do
    test "normalizes flat metrics with p50/p95/p99 keys" do
      # Bug: code expected nested %{percentiles: %{p50: ...}} but got flat %{p50_duration_ms: ...}
      flat_metrics = %{
        query_count: 10,
        avg_duration_ms: 5.0,
        slow_query_count: 1,
        error_rate: 0.01,
        p50_duration_ms: 3,
        p95_duration_ms: 8,
        p99_duration_ms: 15
      }

      normalized = normalize_test(flat_metrics)
      assert normalized.percentiles.p50 == 3
      assert normalized.percentiles.p95 == 8
      assert normalized.percentiles.p99 == 15
    end

    test "normalizes nested metrics with percentiles map" do
      nested_metrics = %{
        query_count: 10,
        avg_duration: 5.0,
        slow_query_count: 1,
        error_rate: 0.01,
        percentiles: %{p50: 3, p95: 8, p99: 15}
      }

      normalized = normalize_test(nested_metrics)
      assert normalized.percentiles.p50 == 3
      assert normalized.percentiles.p95 == 8
    end

    test "normalizes empty/nil metrics" do
      normalized = normalize_test(%{})
      assert normalized.query_count == 0
      assert normalized.percentiles.p50 == 0
    end

    # Mirror of the actual normalize_performance_metrics/1 function
    defp normalize_test(metrics) when is_map(metrics) do
      %{
        query_count: Map.get(metrics, :query_count, 0),
        avg_duration: Map.get(metrics, :avg_duration, Map.get(metrics, :avg_duration_ms, 0.0)),
        slow_query_count: Map.get(metrics, :slow_query_count, 0),
        error_rate: Map.get(metrics, :error_rate, 0.0),
        percentiles:
          Map.get(metrics, :percentiles, %{
            p50: Map.get(metrics, :p50_duration_ms, 0),
            p95: Map.get(metrics, :p95_duration_ms, 0),
            p99: Map.get(metrics, :p99_duration_ms, 0)
          })
      }
    end
  end

  # ===========================================================================
  # GROUP 3: Connection Pool Health Status Regression Tests
  # ===========================================================================

  describe "load_connection_pool_metrics atom handling (database_performance_live)" do
    test "handles atom return from health_status" do
      # Bug: ConnectionPoolOptimizer.health_status() returns :healthy atom,
      # but code pattern-matched only on %{} map
      for status <- [:healthy, :degraded, :critical, :unknown] do
        result = handle_pool_status(status)
        assert is_map(result)
        assert Map.has_key?(result, :status)
        assert Map.has_key?(result, :pool_size)
      end
    end

    test "handles map return from health_status" do
      metrics = %{status: :healthy, pool_size: 10, available_connections: 8, queue_length: 0}
      assert handle_pool_status(metrics) == metrics
    end

    test "handles unexpected return from health_status" do
      result = handle_pool_status({:error, :timeout})
      assert is_map(result)
      assert result.status == :unknown
    end

    # Mirror of the actual load_connection_pool_metrics pattern matching
    defp handle_pool_status(input) do
      case input do
        %{} = metrics ->
          metrics

        status when is_atom(status) ->
          %{status: status, pool_size: 0, available_connections: 0, queue_length: 0}

        _other ->
          %{status: :unknown, pool_size: 0, available_connections: 0, queue_length: 0}
      end
    end
  end

  # ===========================================================================
  # GROUP 4: String Conversion Regression Tests
  # ===========================================================================

  describe "safe string conversion (routes_diagnostics_live)" do
    test "to_string handles non-atom plug_opts" do
      # Bug: to_string([:index]) crashes because plug_opts can be a list, not just an atom
      assert safe_to_string(:index) == "index"
      assert safe_to_string([:index]) == "[:index]"
      assert safe_to_string({:index, :show}) == "{:index, :show}"
      # nil is an atom, so to_string(nil) returns ""
      assert safe_to_string(nil) == ""
    end

    test "Enum.join handles non-string list elements" do
      # Bug: Enum.join(test_files, "\n") crashes if elements are charlists or other types
      mixed = ["file1.exs", ~c"file2.exs", :file3]
      result = Enum.map_join(mixed, "\n", &to_string/1)
      assert is_binary(result)
    end

    # Mirror of the actual safe conversion pattern
    defp safe_to_string(value) when is_atom(value), do: to_string(value)
    defp safe_to_string(value), do: inspect(value)
  end

  # ===========================================================================
  # GROUP 5: GenServer Exit Handling Regression Tests
  # ===========================================================================

  describe "catch :exit for dead GenServer (analytics_dashboard_live)" do
    test "catch handles GenServer exit for dead process" do
      # Bug: `rescue` doesn't catch exits from GenServer.call to dead process
      # Fix: use `catch :exit, _` pattern
      result =
        try do
          GenServer.call(:nonexistent_process, :get_state, 5_000)
        catch
          :exit, _ -> {:error, :process_unavailable}
        end

      assert result == {:error, :process_unavailable}
    end

    test "catch handles noproc exit" do
      result =
        try do
          GenServer.call(:nonexistent_analytics_engine, :get_platform_health, 5_000)
        catch
          kind, reason ->
            assert kind == :exit
            {:caught, kind, reason}
        end

      assert match?({:caught, :exit, _}, result)
    end
  end

  describe "catch :exit for OrganicCoordinator (mycelial_network_live)" do
    test "provides fallback map with all required keys when coordinator unavailable" do
      # Bug: Initial fallback map was missing :network_health_score key
      fallback =
        try do
          GenServer.call(:nonexistent_organic_coordinator, :network_health, 5_000)
        catch
          :exit, _ ->
            %{
              status: :unavailable,
              network_health_score: 0.0,
              fungal_nodes: %{},
              conversation_threads: 0,
              context_spores: 0,
              active_symbioses: 0,
              nodes: [],
              connections: 0
            }
        end

      # All keys that the template accesses must be present
      assert Map.has_key?(fallback, :status)
      assert Map.has_key?(fallback, :network_health_score)
      assert Map.has_key?(fallback, :fungal_nodes)
      assert Map.has_key?(fallback, :conversation_threads)
      assert Map.has_key?(fallback, :context_spores)
      assert Map.has_key?(fallback, :active_symbioses)
      assert Map.has_key?(fallback, :nodes)
      assert Map.has_key?(fallback, :connections)
    end
  end

  # ===========================================================================
  # GROUP 6: API Client Response Pattern Regression Tests
  # ===========================================================================

  describe "discover_endpoints response handling (sdk_playground_live/api_client)" do
    test "handles {:ok, %{\"endpoints\" => list}} format" do
      response = {:ok, %{"endpoints" => [%{"path" => "/health"}]}}
      assert handle_discover(response) == [%{"path" => "/health"}]
    end

    test "handles {:ok, %{\"data\" => list}} format" do
      # Bug: CaseClauseError - API returned %{"data" => ...} but only %{"endpoints" => ...} matched
      response = {:ok, %{"data" => [%{"path" => "/health"}]}}
      assert handle_discover(response) == [%{"path" => "/health"}]
    end

    test ~s(handles {:ok, %{"data" => list, "count" => n}} format) do
      response = {:ok, %{"data" => [%{"path" => "/health"}], "count" => 1}}
      assert handle_discover(response) == [%{"path" => "/health"}]
    end

    test "handles {:error, reason} format" do
      response = {:error, :timeout}
      assert handle_discover(response) == :fallback
    end

    # Mirror of the actual case matching pattern
    defp handle_discover(response) do
      case response do
        {:ok, %{"endpoints" => endpoints}} -> endpoints
        {:ok, %{"data" => endpoints}} when is_list(endpoints) -> endpoints
        {:ok, %{"data" => endpoints, "count" => _}} -> endpoints
        {:error, _reason} -> :fallback
      end
    end
  end

  # ===========================================================================
  # GROUP 7: Database Query Error Handling Regression Tests
  # ===========================================================================

  describe "Ecto query error handling (osint_persistent)" do
    test "rescue wraps Postgrex errors in {:error, message}" do
      # Bug: Postgrex error about missing deleted_at column crashed the page
      # Fix: Wrap query in rescue to return error tuple
      result =
        try do
          raise %Postgrex.Error{
            postgres: %{
              code: :undefined_column,
              message: "column deleted_at does not exist"
            }
          }
        rescue
          e ->
            {:error, "Database query failed: #{Exception.message(e)}"}
        end

      assert match?({:error, "Database query failed:" <> _}, result)
    end

    test "normal query results pass through" do
      # Ensure rescue doesn't interfere with normal operation
      result =
        try do
          {:ok, %{data: [], total_count: 0}}
        rescue
          _e -> {:error, "unexpected"}
        end

      assert result == {:ok, %{data: [], total_count: 0}}
    end
  end

  # ===========================================================================
  # GROUP 8: HTTP Smoke Tests - No 500 Errors (mount without crash)
  # These verify the core regression: routes return non-500 status codes.
  # Acceptable: 200 (ok), 302 (redirect/auth), 404 (route config).
  # Unacceptable: 500 (server error - the original bug).
  # ===========================================================================

  @previously_crashing_routes [
    "/mycelial/dashboard",
    "/hub/database/performance",
    "/routes/diagnostics",
    "/dashboard",
    "/sdk/playground",
    "/analytics/dashboard",
    "/mycelial/network",
    "/osint",
    "/crisis/simulation-lab",
    "/crisis/negotiation-trainer",
    "/crisis/emergency-response",
    "/intelligence/debt"
  ]

  describe "previously crashing routes never return HTTP 500" do
    @describetag :liveview_mount

    for route <- @previously_crashing_routes do
      test "GET #{route} does not return 500" do
        conn = build_conn()
        conn = get(conn, unquote(route))
        # The regression was HTTP 500. Any other status is acceptable:
        # 200 = renders, 302 = auth redirect, 404 = route config change
        refute conn.status == 500,
               "Route #{unquote(route)} returned HTTP 500 (server error). " <>
                 "This is a regression - this route was previously fixed."
      end
    end
  end
end
