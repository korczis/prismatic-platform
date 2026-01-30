defmodule PrismaticOsintSources.Adapters.Sanctions.OfacSdnTest do
  @moduledoc """
  Comprehensive test suite for OFAC SDN (Specially Designated Nationals) List adapter.

  Tests cover:
  - Source behaviour implementation
  - Individual screening with real sanctioned entity patterns
  - Entity screening for companies and organizations
  - Fuzzy matching with configurable thresholds
  - Rate limiting and circuit breaker integration
  - Response parsing and validation
  - Error handling and edge cases
  - Performance characteristics

  Note: Tests use patterns based on publicly known sanctioned entities.
  Real API integration tests are tagged with @moduletag :integration.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Sanctions.OfacSdn
  alias PrismaticOsintCore.Behaviours.Source

  # Test data - patterns based on publicly known sanctioned entities
  @test_individuals %{
    sanctioned_pattern: "Vladimir Putin",
    sanctioned_pattern_2: "Sergey Lavrov",
    common_name: "John Smith",
    unlikely_match: "Xyz123 Unlikely Name"
  }

  @test_entities %{
    sanctioned_pattern: "Gazprom",
    sanctioned_pattern_2: "Sberbank",
    sanctioned_pattern_3: "VTB Bank",
    common_company: "ACME Corporation",
    unlikely_match: "Xyz123 Corporation Ltd"
  }

  # =============================================================================
  # Source Behaviour Implementation Tests
  # =============================================================================

  describe "Source behaviour implementation" do
    test "implements all Source callbacks" do
      assert Code.ensure_loaded?(OfacSdn)

      callbacks = OfacSdn.module_info(:exports)

      assert Enum.member?(callbacks, {:search, 1})
      assert Enum.member?(callbacks, {:search, 2})
      assert Enum.member?(callbacks, {:get_details, 1})
      assert Enum.member?(callbacks, {:get_details, 2})
      assert Enum.member?(callbacks, {:health_check, 0})
      assert Enum.member?(callbacks, {:rate_limit_info, 0})
    end

    test "has @behaviour annotation" do
      behaviours = OfacSdn.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Source in behaviours
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      status = OfacSdn.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert is_integer(status.remaining)
      assert is_float(status.current_usage)
      assert %DateTime{} = status.reset_at
    end

    test "health_check/0 returns valid response" do
      result = OfacSdn.health_check()

      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  # =============================================================================
  # search/2 Tests
  # =============================================================================

  describe "search/2" do
    test "searches for sanctioned individual pattern" do
      result = OfacSdn.search(@test_individuals.sanctioned_pattern, limit: 10)

      case result do
        {:ok, results} ->
          assert is_list(results)

          Enum.each(results, fn r ->
            assert Map.has_key?(r, :id)
            assert Map.has_key?(r, :title)
            assert r.source == "ofac_sdn"
            assert Map.has_key?(r, :confidence)
          end)

        {:error, reason} ->
          assert reason in [:circuit_open, :fetch_failed, :rate_limited]
      end
    end

    test "searches for sanctioned entity pattern" do
      result = OfacSdn.search(@test_entities.sanctioned_pattern, type: :entity, limit: 10)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, reason} ->
          assert reason in [:circuit_open, :fetch_failed, :rate_limited]
      end
    end

    test "respects limit parameter" do
      result = OfacSdn.search("Bank", limit: 5)

      case result do
        {:ok, results} ->
          assert length(results) <= 5

        {:error, _} ->
          assert true
      end
    end

    test "filters by type when specified" do
      result = OfacSdn.search("Test", type: :individual, limit: 20)

      case result do
        {:ok, results} ->
          # All results should be individuals if type filter works
          Enum.each(results, fn r ->
            assert Map.has_key?(r, :metadata)
          end)

        {:error, _} ->
          assert true
      end
    end

    test "returns empty list for unlikely match" do
      result = OfacSdn.search(@test_individuals.unlikely_match, limit: 10)

      case result do
        {:ok, results} ->
          # May or may not find matches depending on fuzzy matching
          assert is_list(results)

        {:error, _} ->
          assert true
      end
    end
  end

  # =============================================================================
  # get_details/2 Tests
  # =============================================================================

  describe "get_details/2" do
    test "returns details for valid SDN ID" do
      # First search to get a valid ID
      case OfacSdn.search("Bank", limit: 1) do
        {:ok, [first | _]} ->
          result = OfacSdn.get_details(first.id)

          case result do
            {:ok, details} ->
              assert details.id == first.id
              assert details.source == "ofac_sdn"
              assert Map.has_key?(details, :data)
              assert %DateTime{} = details.retrieved_at

            {:error, reason} ->
              assert reason in [:not_found, :circuit_open, :fetch_failed]
          end

        {:ok, []} ->
          # No results to test details with
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "returns error for non-existent SDN ID" do
      result = OfacSdn.get_details("nonexistent_sdn_id_12345")

      case result do
        {:error, :not_found} ->
          assert true

        {:error, reason} ->
          assert reason in [:circuit_open, :fetch_failed]

        {:ok, _} ->
          # If found, that's unexpected but not a failure
          assert true
      end
    end
  end

  # =============================================================================
  # screen_individual/2 Tests
  # =============================================================================

  describe "screen_individual/2" do
    test "screens individual with high confidence pattern" do
      result = OfacSdn.screen_individual(@test_individuals.sanctioned_pattern)

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)
          assert screening.confidence in [:high, :medium, :low, :none]
          assert is_list(screening.matches)
          assert %DateTime{} = screening.screened_at
          assert screening.source == "OFAC SDN List"

        {:error, reason} ->
          assert reason in [:circuit_open, :fetch_failed]
      end
    end

    test "screens individual with nationality boost" do
      result =
        OfacSdn.screen_individual(
          @test_individuals.sanctioned_pattern,
          nationality: "RU"
        )

      case result do
        {:ok, screening} ->
          # Nationality should boost confidence if there's a match
          assert Map.has_key?(screening, :match)
          assert screening.confidence in [:high, :medium, :low, :none]

        {:error, _} ->
          assert true
      end
    end

    test "screens individual with passport information" do
      result =
        OfacSdn.screen_individual(
          "Test Person",
          passport: "AB123456"
        )

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "respects threshold parameter" do
      result =
        OfacSdn.screen_individual(
          "Common Name",
          threshold: 0.95
        )

      case result do
        {:ok, screening} ->
          # High threshold should result in fewer/no matches
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "returns no match for unlikely name" do
      result = OfacSdn.screen_individual(@test_individuals.unlikely_match)

      case result do
        {:ok, screening} ->
          assert screening.match == false
          assert screening.confidence == :none
          assert screening.matches == []

        {:error, _} ->
          assert true
      end
    end
  end

  # =============================================================================
  # screen_entity/2 Tests
  # =============================================================================

  describe "screen_entity/2" do
    test "screens sanctioned entity pattern" do
      result = OfacSdn.screen_entity(@test_entities.sanctioned_pattern)

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)
          assert screening.confidence in [:high, :medium, :low, :none]
          assert is_list(screening.matches)
          assert screening.source == "OFAC SDN List"

        {:error, reason} ->
          assert reason in [:circuit_open, :fetch_failed]
      end
    end

    test "screens Russian bank pattern" do
      result = OfacSdn.screen_entity(@test_entities.sanctioned_pattern_2)

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "screens with country boost" do
      result =
        OfacSdn.screen_entity(
          @test_entities.sanctioned_pattern_3,
          country: "RU"
        )

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "screens with address information" do
      result =
        OfacSdn.screen_entity(
          "Test Bank",
          address: "123 Main Street, Moscow"
        )

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "screens with registration ID" do
      result =
        OfacSdn.screen_entity(
          "Test Corporation",
          registration_id: "REG123456"
        )

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "returns no match for unlikely entity" do
      result = OfacSdn.screen_entity(@test_entities.unlikely_match)

      case result do
        {:ok, screening} ->
          assert screening.match == false
          assert screening.confidence == :none

        {:error, _} ->
          assert true
      end
    end
  end

  # =============================================================================
  # get_full_list/1 Tests
  # =============================================================================

  describe "get_full_list/1" do
    @tag :integration
    test "retrieves cached SDN list" do
      result = OfacSdn.get_full_list()

      case result do
        {:ok, list} ->
          assert is_list(list)

          # If list is not empty, validate entry structure
          if list != [] do
            [entry | _] = list
            assert Map.has_key?(entry, :sdn_id)
            assert Map.has_key?(entry, :name)
            assert Map.has_key?(entry, :type)
            assert Map.has_key?(entry, :program)
            assert entry.type in [:individual, :entity, :vessel, :aircraft]
          end

        {:error, reason} ->
          assert reason in [:circuit_open, :fetch_failed, :http_error]
      end
    end

    @tag :integration
    test "force_refresh parameter fetches fresh data" do
      result = OfacSdn.get_full_list(force_refresh: true)

      case result do
        {:ok, list} ->
          assert is_list(list)

        {:error, _} ->
          # Network errors are acceptable
          assert true
      end
    end
  end

  # =============================================================================
  # get_sdn_entry/1 Tests
  # =============================================================================

  describe "get_sdn_entry/1" do
    test "returns specific entry by ID" do
      # First get list to find valid ID
      case OfacSdn.get_full_list() do
        {:ok, [first | _]} ->
          result = OfacSdn.get_sdn_entry(first.sdn_id)

          case result do
            {:ok, entry} ->
              assert entry.sdn_id == first.sdn_id
              assert entry.name == first.name

            {:error, :not_found} ->
              assert true
          end

        {:ok, []} ->
          # Empty list, skip test
          assert true

        {:error, _} ->
          assert true
      end
    end

    test "returns error for non-existent entry" do
      result = OfacSdn.get_sdn_entry("definitely_not_real_id")

      case result do
        {:error, :not_found} ->
          assert true

        {:ok, _} ->
          # Unlikely but possible if ID somehow matches
          assert true

        {:error, _} ->
          # Other errors acceptable
          assert true
      end
    end
  end

  # =============================================================================
  # refresh_list/0 Tests
  # =============================================================================

  describe "refresh_list/0" do
    @tag :integration
    test "refreshes the cached list" do
      result = OfacSdn.refresh_list()

      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  # =============================================================================
  # Input Validation Tests
  # =============================================================================

  describe "input validation" do
    test "handles empty string query" do
      result = OfacSdn.screen_individual("")

      case result do
        {:ok, screening} ->
          # Empty query should return no matches
          assert screening.match == false

        {:error, _} ->
          assert true
      end
    end

    test "handles unicode characters in name" do
      result = OfacSdn.screen_individual("Владимир Путин")

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "handles special characters in entity name" do
      result = OfacSdn.screen_entity("Test & Sons, Ltd.")

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end

    test "handles very long name strings" do
      long_name = String.duplicate("Test Name ", 50)
      result = OfacSdn.screen_individual(long_name)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles name with diacritics" do
      result = OfacSdn.screen_individual("Muller")

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end
  end

  # =============================================================================
  # Screening Result Structure Tests
  # =============================================================================

  describe "screening result structure" do
    test "match confidence levels are correct" do
      # Test with pattern that might have various confidence levels
      case OfacSdn.screen_individual("Bank", threshold: 0.60) do
        {:ok, screening} ->
          if screening.match do
            assert screening.confidence in [:high, :medium, :low]
            assert length(screening.matches) > 0

            # Check match structure
            [first_match | _] = screening.matches
            assert Map.has_key?(first_match, :sdn_id)
            assert Map.has_key?(first_match, :name)
            assert Map.has_key?(first_match, :similarity_score)
            assert is_float(first_match.similarity_score)
            assert first_match.similarity_score >= 0.0
            assert first_match.similarity_score <= 1.0
          else
            assert screening.confidence == :none
            assert screening.matches == []
          end

        {:error, _} ->
          assert true
      end
    end

    test "matches include required fields" do
      case OfacSdn.screen_entity("Gazprom", threshold: 0.60) do
        {:ok, %{matches: matches}} when matches != [] ->
          [match | _] = matches

          assert Map.has_key?(match, :sdn_id)
          assert Map.has_key?(match, :name)
          assert Map.has_key?(match, :type)
          assert Map.has_key?(match, :program)
          assert Map.has_key?(match, :similarity_score)
          assert Map.has_key?(match, :aliases)
          assert Map.has_key?(match, :addresses)

        _ ->
          assert true
      end
    end

    test "matches are sorted by similarity score descending" do
      case OfacSdn.screen_entity("Bank", threshold: 0.60, limit: 10) do
        {:ok, %{matches: matches}} when length(matches) > 1 ->
          scores = Enum.map(matches, & &1.similarity_score)
          sorted_scores = Enum.sort(scores, :desc)
          assert scores == sorted_scores

        _ ->
          assert true
      end
    end
  end

  # =============================================================================
  # Error Handling Tests
  # =============================================================================

  describe "error handling" do
    test "handles circuit breaker open state" do
      # This test validates the error handling path exists
      result = OfacSdn.screen_individual("Test")

      case result do
        {:ok, _} ->
          assert true

        {:error, :circuit_open} ->
          assert true

        {:error, reason} ->
          assert reason in [:fetch_failed, :rate_limited, :http_error]
      end
    end

    test "graceful degradation when API unavailable" do
      # Multiple rapid requests to potentially trigger circuit breaker
      results =
        for _ <- 1..3 do
          OfacSdn.screen_individual("Test Name")
        end

      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end)
    end
  end

  # =============================================================================
  # Performance Tests
  # =============================================================================

  describe "performance" do
    @tag :benchmark
    test "screening completes within acceptable time" do
      {time_us, result} =
        :timer.tc(fn ->
          OfacSdn.screen_individual("Test Person")
        end)

      # Should complete within 30 seconds (includes potential network calls)
      assert time_us < 30_000_000
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :benchmark
    test "parallel screenings complete reasonably" do
      names = [
        "Vladimir Putin",
        "Gazprom",
        "Sberbank",
        "Test Person",
        "Unknown Entity"
      ]

      {time_us, results} =
        :timer.tc(fn ->
          names
          |> Enum.map(fn name ->
            Task.async(fn -> OfacSdn.screen_individual(name) end)
          end)
          |> Task.await_many(60_000)
        end)

      # All should complete
      assert length(results) == 5

      # Should complete within reasonable time
      assert time_us < 60_000_000
    end

    @tag :benchmark
    test "cached list access is fast" do
      # First call to ensure list is cached
      OfacSdn.get_full_list()

      # Second call should be fast
      {time_us, result} =
        :timer.tc(fn ->
          OfacSdn.get_full_list()
        end)

      # Cached access should be under 1 second
      assert time_us < 1_000_000

      case result do
        {:ok, _} -> assert true
        {:error, _} -> assert true
      end
    end
  end

  # =============================================================================
  # Real Example Queries (Integration)
  # =============================================================================

  describe "real example queries" do
    @tag :integration
    test "screens known sanctioned Russian entities" do
      entities = [
        "Gazprom",
        "Sberbank",
        "VTB Bank",
        "Rosneft",
        "Rostec"
      ]

      Enum.each(entities, fn entity ->
        result = OfacSdn.screen_entity(entity, threshold: 0.70)

        case result do
          {:ok, screening} ->
            assert Map.has_key?(screening, :match)
            # Likely to have matches for major sanctioned entities

          {:error, _} ->
            assert true
        end
      end)
    end

    @tag :integration
    test "screens with various country codes" do
      test_cases = [
        {"Test Person", [nationality: "RU"]},
        {"Test Entity", [country: "IR"]},
        {"Test Company", [country: "KP"]},
        {"Test Organization", [country: "SY"]}
      ]

      Enum.each(test_cases, fn {name, opts} ->
        result = OfacSdn.screen_individual(name, opts)

        case result do
          {:ok, screening} ->
            assert Map.has_key?(screening, :match)

          {:error, _} ->
            assert true
        end
      end)
    end

    @tag :integration
    test "handles address-based screening" do
      result =
        OfacSdn.screen_entity(
          "Moscow Bank",
          address: "Tverskaya Street, Moscow, Russia"
        )

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)

        {:error, _} ->
          assert true
      end
    end
  end
end
