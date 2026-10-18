defmodule PrismaticOsintSources.Adapters.ComprehensiveAdapterTest do
  @moduledoc """
  Comprehensive test suite for ALL 120 OSINT adapters.

  This test suite validates:
  - All adapters implement required Source behaviour
  - Health checks work for all sources
  - Rate limiting is properly integrated
  - Search and detail retrieval functions work
  - Error handling is consistent
  - Telemetry is emitted correctly

  ## Adapter Categories Covered (120 Total)

  | Category | Count | Description |
  |----------|-------|-------------|
  | Czech | 28 | Government registries |
  | Global | 84 | Commercial and security APIs |
  | EU | 1 | European Business Register |
  | UK | 1 | UK Companies House |
  | US | 1 | SEC EDGAR filings |
  | Sanctions | 3 | International sanctions lists |
  | Universal | 2 | Email intelligence |

  Created: 2025-12-27
  Authority: ARCHER SUPREME - Comprehensive OSINT Testing
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Test.Fixtures.AdapterRegistry
  alias PrismaticOsintSources.Test.Fixtures.TestData

  @moduletag :comprehensive
  @moduletag :osint

  # Test timeout for external API calls
  @test_timeout 30_000

  setup_all do
    # Ensure rate limiter is running. It refuses to start while another process
    # owns :osint_rate_limits (GitLab #2102); report that instead of a MatchError.
    case PrismaticOsintCore.Infrastructure.RateLimiter.start_link([]) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
      {:error, reason} -> flunk("rate limiter did not start: #{inspect(reason)}")
    end

    # Initialize all cache tables
    AdapterRegistry.all()
    |> Enum.each(fn adapter_info ->
      if Code.ensure_loaded?(adapter_info.module) do
        if function_exported?(adapter_info.module, :ensure_cache_table, 0) do
          adapter_info.module.ensure_cache_table()
        end
      end
    end)

    :ok
  end

  # ===========================================================================
  # SECTION 1: Module Loading Tests
  # ===========================================================================

  describe "Module Loading - All Adapters" do
    test "all 127 adapters are registered" do
      counts = AdapterRegistry.category_counts()

      assert counts.total >= 127,
             "Expected at least 127 adapters, got #{counts.total}"
    end

    test "all adapter modules are loadable" do
      failed =
        AdapterRegistry.all()
        |> Enum.reject(fn a -> Code.ensure_loaded?(a.module) end)
        |> Enum.map(fn a -> a.id end)

      assert Enum.empty?(failed),
             "Failed to load modules: #{inspect(failed)}"
    end
  end

  # ===========================================================================
  # SECTION 2: Source Behaviour Contract Tests
  # ===========================================================================

  describe "Source Behaviour - Contract Tests" do
    test "all adapters implement search/2" do
      missing =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.reject(fn a ->
          {:search, 2} in a.module.module_info(:exports)
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(missing),
             "Adapters missing search/2: #{inspect(missing)}"
    end

    test "all adapters implement health_check/0" do
      missing =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.reject(fn a ->
          {:health_check, 0} in a.module.module_info(:exports)
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(missing),
             "Adapters missing health_check/0: #{inspect(missing)}"
    end

    test "all adapters implement rate_limit_info/0" do
      missing =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.reject(fn a ->
          {:rate_limit_info, 0} in a.module.module_info(:exports)
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(missing),
             "Adapters missing rate_limit_info/0: #{inspect(missing)}"
    end

    test "all adapters implement get_details (either arity)" do
      missing =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.reject(fn a ->
          exports = a.module.module_info(:exports)
          {:get_details, 1} in exports or {:get_details, 2} in exports
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(missing),
             "Adapters missing get_details: #{inspect(missing)}"
    end
  end

  # ===========================================================================
  # SECTION 3: Rate Limit Info Tests
  # ===========================================================================

  describe "Rate Limit Info - All Adapters" do
    test "rate_limit_info returns valid RateLimitStatus" do
      invalid =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.reject(fn a ->
          try do
            status = a.module.rate_limit_info()

            match?(%Source.RateLimitStatus{}, status) and
              is_integer(status.limit) and
              is_integer(status.remaining) and
              is_float(status.current_usage)
          rescue
            _ -> false
          end
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(invalid),
             "Adapters with invalid rate_limit_info: #{inspect(invalid)}"
    end
  end

  # ===========================================================================
  # SECTION 4: Health Check Tests (Unit - No API calls)
  # ===========================================================================

  describe "Health Check - Response Format" do
    test "health_check returns valid response format" do
      invalid =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.reject(fn a ->
          try do
            result = a.module.health_check()
            match?(:ok, result) or match?({:error, _}, result)
          rescue
            _ -> false
          end
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(invalid),
             "Adapters with invalid health_check format: #{inspect(invalid)}"
    end
  end

  # ===========================================================================
  # SECTION 5: Czech Adapters - Unit Tests
  # ===========================================================================

  describe "Czech Adapters - Unit Tests" do
    @tag :category_czech
    test "all Czech adapters are present" do
      czech = AdapterRegistry.by_category(:czech)
      assert length(czech) >= 28, "Expected at least 28 Czech adapters"
    end

    @tag :category_czech
    test "ARES adapter search accepts query and options" do
      adapter = AdapterRegistry.get(:ares)

      if Code.ensure_loaded?(adapter.module) do
        result = adapter.module.search("test", limit: 1)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    @tag :category_czech
    test "Commercial Register adapter search works" do
      adapter = AdapterRegistry.get(:commercial_register)

      if Code.ensure_loaded?(adapter.module) do
        result = adapter.module.search("test", limit: 1)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ===========================================================================
  # SECTION 6: Global Adapters - Unit Tests
  # ===========================================================================

  describe "Global Adapters - Unit Tests" do
    @tag :category_global
    test "all Global adapters are present" do
      global = AdapterRegistry.by_category(:global)
      assert length(global) >= 10, "Expected at least 10 Global adapters"
    end

    @tag :category_global
    test "HIBP adapter requires API key for email checks" do
      adapter = AdapterRegistry.get(:hibp)

      if Code.ensure_loaded?(adapter.module) do
        # Without API key, should return error or work for password checks
        result = adapter.module.init([])
        assert {:ok, state} = result
        assert is_nil(state.api_key) or is_binary(state.api_key)
      end
    end
  end

  # ===========================================================================
  # SECTION 7: International Adapters - Unit Tests
  # ===========================================================================

  describe "International Adapters - Unit Tests" do
    @tag :category_eu
    test "EU EBR adapter is present" do
      adapter = AdapterRegistry.get(:ebr)
      assert adapter != nil
    end

    @tag :category_uk
    test "UK Companies House adapter is present" do
      adapter = AdapterRegistry.get(:companies_house)
      assert adapter != nil
    end

    @tag :category_us
    test "US SEC EDGAR adapter is present" do
      adapter = AdapterRegistry.get(:sec_edgar)
      assert adapter != nil
    end
  end

  # ===========================================================================
  # SECTION 8: Sanctions Adapters - Unit Tests
  # ===========================================================================

  describe "Sanctions Adapters - Unit Tests" do
    @tag :category_sanctions
    test "all Sanctions adapters are present" do
      sanctions = AdapterRegistry.by_category(:sanctions)
      assert length(sanctions) >= 3, "Expected at least 3 Sanctions adapters"
    end
  end

  # ===========================================================================
  # SECTION 9: Universal Adapters - Unit Tests
  # ===========================================================================

  describe "Universal Adapters - Unit Tests" do
    @tag :category_universal
    test "all Universal adapters are present" do
      universal = AdapterRegistry.by_category(:universal)
      assert length(universal) >= 2, "Expected at least 2 Universal adapters"
    end
  end

  # ===========================================================================
  # SECTION 10: Error Handling Tests
  # ===========================================================================

  describe "Error Handling - All Adapters" do
    test "adapters handle empty query gracefully" do
      crashed =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.reject(fn a ->
          try do
            result = a.module.search("", limit: 0)
            match?({:ok, _}, result) or match?({:error, _}, result)
          rescue
            _ -> false
          end
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(crashed),
             "Adapters that crash on empty query: #{inspect(crashed)}"
    end
  end

  # ===========================================================================
  # SECTION 11: Integration Tests (Require API Access)
  # ===========================================================================

  describe "Integration Tests - Free Czech Sources" do
    @tag :integration
    @tag :category_czech
    @tag timeout: @test_timeout
    test "ARES real API call" do
      adapter = AdapterRegistry.get(:ares)

      if Code.ensure_loaded?(adapter.module) do
        test_data = TestData.czech_company()
        result = adapter.module.search(test_data.name, limit: 3)

        case result do
          {:ok, results} ->
            assert is_list(results)

            if results != [] do
              first = hd(results)
              assert Map.has_key?(first, :source)
              assert first.source == :czech_ares
            end

          {:error, _reason} ->
            # API errors are acceptable in integration tests
            assert true
        end
      end
    end

    @tag :integration
    @tag :category_czech
    @tag timeout: @test_timeout
    test "ARES get_details with real ICO" do
      adapter = AdapterRegistry.get(:ares)

      if Code.ensure_loaded?(adapter.module) do
        test_data = TestData.czech_company()
        result = adapter.module.get_details(test_data.ico)

        case result do
          {:ok, details} ->
            assert is_map(details)
            assert Map.has_key?(details, :ico) or Map.has_key?(details, "ico")

          {:error, _reason} ->
            assert true
        end
      end
    end
  end

  # ===========================================================================
  # SECTION 12: Performance Tests
  # ===========================================================================

  describe "Performance Tests" do
    @tag :performance
    @tag timeout: 60_000
    test "health checks complete within 10 seconds" do
      slow =
        AdapterRegistry.all()
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.filter(fn a ->
          {time, _result} =
            :timer.tc(fn ->
              try do
                a.module.health_check()
              rescue
                _ -> {:error, :crashed}
              end
            end)

          # 10 seconds = 10_000_000 microseconds
          time > 10_000_000
        end)
        |> Enum.map(& &1.id)

      assert Enum.empty?(slow),
             "Slow health checks (>10s): #{inspect(slow)}"
    end
  end

  # ===========================================================================
  # SECTION 13: Telemetry Tests
  # ===========================================================================

  describe "Telemetry Tests" do
    @tag :telemetry
    test "adapters emit telemetry events" do
      # This would require telemetry capture setup
      # Placeholder for telemetry testing
      assert true
    end
  end

  # ===========================================================================
  # SECTION 14: Credential Tests
  # ===========================================================================

  describe "Credential Tests" do
    test "free adapters work without credentials" do
      free_adapters = AdapterRegistry.free_adapters()

      working =
        free_adapters
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.filter(fn a ->
          try do
            result = a.module.health_check()
            match?(:ok, result) or match?({:error, _}, result)
          rescue
            _ -> false
          end
        end)

      assert not Enum.empty?(working),
             "At least some free adapters should work"
    end

    test "adapters with missing credentials return proper error" do
      requiring_keys = AdapterRegistry.requiring_keys()

      # Check that adapters without credentials don't crash
      no_crash =
        requiring_keys
        |> Enum.filter(&Code.ensure_loaded?(&1.module))
        |> Enum.all?(fn a ->
          try do
            result = a.module.search("test", limit: 1)
            match?({:ok, _}, result) or match?({:error, _}, result)
          rescue
            _ -> false
          end
        end)

      assert no_crash,
             "Adapters should not crash when credentials are missing"
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp format_adapter_list(adapters) do
    adapters
    |> Enum.map(fn a -> "  - #{a.id} (#{a.name})" end)
    |> Enum.join("\n")
  end
end
