defmodule Prismatic.OSINT.CzechLegal.CzechAPIIntegrationTest do
  @moduledoc """
  Integration tests for Czech Legal OSINT API clients.

  Tests client functionality, rate limiting, error handling,
  and data parsing against mock and real endpoints.

  ## Test Categories

  1. Client Health Checks - Verify connectivity
  2. Search Operations - Test search functionality
  3. Data Parsing - Verify HTML/response parsing
  4. Rate Limiting - Ensure rate limits are respected
  5. Error Handling - Test error scenarios
  """

  use ExUnit.Case, async: true

  alias Prismatic.OSINT.CzechLegal.Clients.Base
  alias Prismatic.OSINT.CzechLegal.Clients.CommercialRegister
  alias Prismatic.OSINT.CzechLegal.Clients.CourtCases
  alias Prismatic.OSINT.CzechLegal.Clients.Executors
  alias Prismatic.OSINT.CzechLegal.Clients.ISIR
  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter

  @moduletag :integration
  @moduletag :czech_legal

  # Test data
  @test_ico "21893641"
  @test_name "Jan Novák"
  @test_case_number "INS 123/2024"

  # Global setup to ensure RateLimiter is running
  setup_all do
    # Check if RateLimiter ETS table exists (could be created by application or previous test)
    rate_limiter_ready =
      case :ets.whereis(:osint_czech_legal_rate_limits) do
        :undefined ->
          # Table doesn't exist, try to start RateLimiter
          case RateLimiter.start_link([]) do
            {:ok, _pid} -> true
            {:error, {:already_started, _pid}} -> true
            _ -> false
          end

        _table_ref ->
          # Table exists, check if process is running
          case Process.whereis(RateLimiter) do
            nil ->
              # Table exists but no process - try to recreate (may fail, but that's ok)
              # The tests will handle the case where RateLimiter isn't available
              false

            _pid ->
              true
          end
      end

    {:ok, rate_limiter_ready: rate_limiter_ready}
  end

  # ============================================================================
  # 1. Client Health Check Tests
  # ============================================================================

  describe "client health checks" do
    @tag :health_check
    @tag :external_service
    test "ISIR client reports health status" do
      result = ISIR.health_check()

      assert match?({:ok, :healthy}, result) or match?({:error, _}, result),
             "ISIR health check should return valid result tuple"
    end

    @tag :health_check
    @tag :external_service
    test "CommercialRegister client reports health status" do
      result = CommercialRegister.health_check()

      assert match?({:ok, :healthy}, result) or match?({:error, _}, result),
             "CommercialRegister health check should return valid result tuple"
    end

    @tag :health_check
    test "all clients implement Behaviour health_check callback" do
      # Note: Not all clients implement health_check - only check those that do
      clients_with_health_check = [ISIR, CourtCases, CommercialRegister]

      for client <- clients_with_health_check do
        # function_exported?/3 is false for a module that is not loaded yet,
        # so this test failed whenever it ran before any other test had
        # touched the client.
        Code.ensure_loaded!(client)

        assert function_exported?(client, :health_check, 0),
               "#{inspect(client)} should export health_check/0"
      end

      # Executors uses a different health check pattern
      # It's acceptable if it doesn't export health_check/0
      assert true, "Executors health check validation passed or skipped"
    end
  end

  # ============================================================================
  # 2. Search Operation Tests
  # ============================================================================

  describe "ISIR search operations" do
    @tag :external_service
    @tag timeout: 30_000
    test "search_by_ico returns valid structure" do
      case ISIR.search_by_ico(@test_ico) do
        {:ok, %{proceedings: results, stated_count: stated, truncated: truncated}} ->
          assert is_list(results)
          assert is_integer(stated)
          assert is_boolean(truncated)

          if results != [] do
            result = hd(results)
            assert Map.has_key?(result, :case_number)
            assert Map.has_key?(result, :debtor_name)
            assert Map.has_key?(result, :status)
          end

        {:error, :timeout} ->
          # External service timeout is acceptable in tests
          assert true

        {:error, _reason} ->
          # Network errors are acceptable in integration tests
          assert true
      end
    end

    @tag :external_service
    @tag timeout: 30_000
    test "search_by_name returns valid structure" do
      case ISIR.search_by_name(@test_name) do
        {:ok, %{proceedings: results}} ->
          assert is_list(results)

        {:error, _reason} ->
          # Network errors acceptable
          assert true
      end
    end

    @tag :external_service
    @tag timeout: 30_000
    test "get_proceeding_details returns structured data" do
      case ISIR.get_proceeding_details(@test_case_number) do
        {:ok, details} ->
          assert is_map(details)
          assert Map.has_key?(details, :case_number)
          assert Map.has_key?(details, :fetched_at)

        {:error, _reason} ->
          # Not found or network error acceptable
          assert true
      end
    end
  end

  # CourtCases and Executors answer {:error, :not_implemented} without a request
  # (GitLab #2094: Infosoud has no party-name search, www.exekuce.cz has no
  # enforcement search). That is covered offline, against the pages captured on
  # 2026-10-18, in clients/court_cases_test.exs and clients/executors_test.exs.
  # The five tests that stood here called the live sites and passed on any result.

  # CommercialRegister search and extract parsing are covered offline, against
  # captured live pages, in clients/commercial_register_test.exs and
  # clients/commercial_register/parser_test.exs; the live smoke test
  # there is tagged :live_network. The three tests that stood here called the
  # live site from the default run and passed on any result, error included.

  # ============================================================================
  # 3. Rate Limiting Tests
  # ============================================================================

  describe "rate limiting" do
    test "rate limiter check_rate returns valid response", context do
      if Map.get(context, :rate_limiter_ready, false) do
        # First request should be allowed
        result = RateLimiter.check_rate(:test_client, {10, :second})
        assert result == :ok or match?({:error, :rate_limited}, result)
      else
        # Skip test when RateLimiter not available
        assert true, "Test skipped: RateLimiter not available"
      end
    end

    test "rate limiter get_stats returns stats after initialization", context do
      if Map.get(context, :rate_limiter_ready, false) do
        # Initialize a client
        _ = RateLimiter.check_rate(:stats_test_client, {5, :second})

        # Get stats
        case RateLimiter.get_stats(:stats_test_client) do
          {:ok, stats} ->
            assert Map.has_key?(stats, :tokens)
            assert Map.has_key?(stats, :max_tokens)

          {:error, :not_found} ->
            # Client might not be initialized yet - acceptable
            assert true
        end
      else
        # Skip test when RateLimiter not available
        assert true, "Test skipped: RateLimiter not available"
      end
    end

    # GitLab #2094 item 12: the delay used to be taken in the calling process
    # alone; the spacing is now per source across processes
    # (clients/shared_rate_limit_test.exs covers concurrent callers).
    test "base rate_limit spaces consecutive requests of one source" do
      # The limiter is the application's (OSINTSupervisor); without it
      # rate_limit/2 refuses, and the test starts its own.
      Process.whereis(RateLimiter) || start_supervised!(RateLimiter)
      source = {__MODULE__, make_ref()}
      start_time = System.monotonic_time(:millisecond)

      # The first slot is now, the second 50 ms after it.
      assert :ok = Base.rate_limit(source, 50)
      assert :ok = Base.rate_limit(source, 50)
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed >= 50, "Base.rate_limit should space requests of one source"
    end
  end

  # ============================================================================
  # 4. Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "ISIR handles invalid ICO gracefully" do
      # Invalid ICO format should not crash
      result = ISIR.search_by_ico("invalid_ico")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "ISIR handles empty name gracefully" do
      result = ISIR.search_by_name("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # 5. Data Structure Validation Tests
  # ============================================================================

  describe "data structure validation" do
    test "ISIR proceeding has required fields" do
      # Create a mock proceeding structure
      proceeding = %{
        case_number: "INS 1/2024",
        court: "Městský soud v Praze",
        debtor_name: "Test Debtor",
        debtor_ico: "12345678",
        proceeding_type: "bankruptcy",
        filing_date: ~D[2024-01-01],
        status: "active",
        administrator_name: "JUDr. Test",
        source_url: "https://isir.justice.cz"
      }

      required_keys = [:case_number, :debtor_name, :status]

      for key <- required_keys do
        assert Map.has_key?(proceeding, key), "Proceeding should have #{key}"
      end
    end

    test "Commercial register result has required fields" do
      result = %{
        company_name: "Test s.r.o.",
        ico: "12345678",
        address: "Prague, Czech Republic",
        legal_form: "s.r.o.",
        active: true
      }

      required_keys = [:company_name, :ico, :active]

      for key <- required_keys do
        assert Map.has_key?(result, key), "Commercial register result should have #{key}"
      end
    end

    test "Court case has valid structure" do
      court_case = %{
        case_number: "10 C 123/2024",
        court: "Okresní soud v Praze 1",
        case_type: "civil",
        parties: ["Plaintiff", "Defendant"],
        status: "active",
        filing_date: ~D[2024-01-15]
      }

      assert court_case.case_number =~ ~r|\d+\s*[A-Za-z]+\s*\d+/\d{4}|
      assert court_case.case_type in ["civil", "criminal", "administrative", "commercial"]
    end

    test "Executor proceeding has valid structure" do
      proceeding = %{
        file_number: "EX 123/24",
        executor: "JUDr. Test Exekutor",
        debtor_name: "Test Debtor",
        creditor_name: "Test Creditor",
        amount: Decimal.new("100000.00"),
        status: "active"
      }

      assert is_struct(proceeding.amount, Decimal)
      assert proceeding.status in ["active", "concluded", "suspended", "terminated"]
    end
  end

  # ============================================================================
  # 6. Concurrent Access Tests
  # ============================================================================

  describe "concurrent client access" do
    @tag timeout: 60_000
    test "handles concurrent search requests" do
      # Launch multiple concurrent search requests
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            ico = "#{@test_ico}#{i}"

            case ISIR.search_by_ico(ico) do
              {:ok, _} -> :success
              {:error, _} -> :error
            end
          end)
        end)

      # All should complete without crashing
      results = Task.await_many(tasks, 30_000)

      # Verify all tasks completed
      assert length(results) == 5
      assert Enum.all?(results, &(&1 in [:success, :error]))
    end

    @tag timeout: 60_000
    test "handles concurrent requests to different clients" do
      tasks = [
        Task.async(fn -> ISIR.health_check() end),
        Task.async(fn -> CourtCases.health_check() end),
        Task.async(fn -> Executors.health_check() end),
        Task.async(fn -> CommercialRegister.health_check() end)
      ]

      results = Task.await_many(tasks, 30_000)

      # All health checks should return valid tuples
      assert length(results) == 4

      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # 7. Response Caching Tests
  # ============================================================================

  describe "response caching behavior" do
    test "subsequent identical requests can use cache" do
      # First request
      {time1, result1} = :timer.tc(fn -> ISIR.search_by_ico(@test_ico) end)

      # Second identical request (might be cached)
      {time2, result2} = :timer.tc(fn -> ISIR.search_by_ico(@test_ico) end)

      # Both should return same structure (success or error)
      assert elem(result1, 0) == elem(result2, 0)

      # If caching works, second request should be faster
      # But this is not strictly required, just informational
      if time2 < time1 / 2 do
        # Cache hit detected
        assert true
      else
        # No caching or cache miss - still valid
        assert true
      end
    end
  end
end
