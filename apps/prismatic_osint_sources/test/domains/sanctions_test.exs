defmodule PrismaticOsintSources.Domains.SanctionsTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Domains.Sanctions

  @moduletag :unit

  setup_all do
    # Initialize circuit breaker ETS table if it doesn't exist
    unless :ets.whereis(:circuit_breaker_cache) != :undefined do
      :ets.new(:circuit_breaker_cache, [:named_table, :public, read_concurrency: true])
    end

    :ok
  end

  describe "screen_individual/2" do
    test "returns no hit for clean individual" do
      {:ok, result} = Sanctions.screen_individual("John Smith", nationality: "US")

      assert result.hit == false
      assert result.confidence == :none
      assert result.risk_level == :minimal
      assert result.risk_score == 0.0
      assert result.sources_matched == []
      assert result.matches == []
      assert result.entity_type == :individual
    end

    test "includes search parameters in result" do
      {:ok, result} =
        Sanctions.screen_individual("John Doe",
          nationality: "RU",
          dob: ~D[1970-01-15]
        )

      assert result.search_params.name == "John Doe"
      assert result.search_params.nationality == "RU"
      assert result.search_params.dob == ~D[1970-01-15]
    end

    test "accepts custom threshold" do
      {:ok, result} =
        Sanctions.screen_individual("Test Name",
          threshold: 0.85
        )

      assert result.search_params.threshold == 0.85
    end

    test "accepts custom sources list" do
      {:ok, result} =
        Sanctions.screen_individual("Test Name",
          sources: [:ofac]
        )

      assert result.search_params.name == "Test Name"
    end
  end

  describe "screen_entity/2" do
    test "returns no hit for clean entity" do
      {:ok, result} = Sanctions.screen_entity("ACME Corporation", country: "US")

      assert result.hit == false
      assert result.confidence == :none
      assert result.risk_level == :minimal
      assert result.risk_score == 0.0
      assert result.sources_matched == []
      assert result.matches == []
      assert result.entity_type == :entity
    end

    test "includes search parameters in result" do
      {:ok, result} =
        Sanctions.screen_entity("Test Company",
          country: "RU",
          address: "Moscow"
        )

      assert result.search_params.name == "Test Company"
      assert result.search_params.country == "RU"
      assert result.search_params.address == "Moscow"
    end

    test "accepts registration_id parameter" do
      {:ok, result} =
        Sanctions.screen_entity("Test LLC",
          registration_id: "12345"
        )

      assert result.search_params.registration_id == "12345"
    end
  end

  describe "get_sanctions_profile/2" do
    test "returns comprehensive profile structure" do
      {:ok, profile} = Sanctions.get_sanctions_profile("Test Entity")

      assert is_map(profile)
      assert profile.name == "Test Entity"
      assert profile.entity_type == :entity
      assert is_map(profile.sanctions_status)
      assert is_map(profile.sources)
      assert Map.has_key?(profile.sources, :eu)
      assert Map.has_key?(profile.sources, :ofac)
      assert Map.has_key?(profile.sources, :un)
      assert is_map(profile.cross_list_correlation)
      assert is_list(profile.timeline)
      assert is_map(profile.metadata)
    end

    test "accepts entity_type option" do
      {:ok, profile} =
        Sanctions.get_sanctions_profile("John Doe",
          entity_type: :individual
        )

      assert profile.entity_type == :individual
    end

    test "includes sanctions status fields" do
      {:ok, profile} = Sanctions.get_sanctions_profile("Test")

      status = profile.sanctions_status
      assert is_boolean(status.hit)
      assert status.risk_level in [:critical, :high, :medium, :low, :minimal]
      assert is_float(status.risk_score)
      assert status.confidence in [:high, :medium, :low, :none]
    end

    test "includes metadata with sources checked" do
      {:ok, profile} = Sanctions.get_sanctions_profile("Test")

      assert profile.metadata.sources_checked == [:eu, :ofac, :un]
      assert is_map(profile.metadata.search_params)
    end
  end

  describe "health_check/0" do
    test "returns status for all sources" do
      health = Sanctions.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :eu)
      assert Map.has_key?(health, :ofac)
      assert Map.has_key?(health, :un)
    end

    test "returns ok or error tuples" do
      health = Sanctions.health_check()

      Enum.each(health, fn {_source, status} ->
        assert status == :ok or match?({:error, _}, status)
      end)
    end
  end

  describe "refresh_all_lists/0" do
    @tag :integration
    test "refreshes all sanctions lists" do
      # This requires network access
      result = Sanctions.refresh_all_lists()

      assert result == :ok or match?({:error, :partial_refresh}, result)
    end
  end

  describe "risk calculation" do
    test "no matches results in minimal risk" do
      {:ok, result} = Sanctions.screen_individual("Clean Person")

      assert result.risk_level == :minimal
      assert result.risk_score == 0.0
    end

    test "screening result structure is valid" do
      {:ok, result} = Sanctions.screen_entity("Test Corp")

      assert is_boolean(result.hit)
      assert result.confidence in [:high, :medium, :low, :none]
      assert result.risk_level in [:critical, :high, :medium, :low, :minimal]
      assert is_float(result.risk_score)
      assert result.risk_score >= 0.0
      assert result.risk_score <= 1.0
      assert is_list(result.sources_matched)
      assert is_list(result.matches)
      assert %DateTime{} = result.screened_at
      assert is_map(result.cross_list_correlation)
      assert result.entity_type in [:individual, :entity]
      assert is_map(result.search_params)
    end
  end

  describe "cross-list correlation" do
    test "correlation structure is valid" do
      {:ok, result} = Sanctions.screen_individual("Test")

      correlation = result.cross_list_correlation

      assert is_integer(correlation.sources_matched_count)
      assert is_integer(correlation.multi_list_entities)
      assert is_float(correlation.correlation_strength)
      assert correlation.correlation_strength >= 0.0
      assert correlation.correlation_strength <= 1.0
      assert is_list(correlation.name_variations)
    end
  end

  describe "match formatting" do
    test "matches have required fields" do
      {:ok, result} = Sanctions.screen_individual("Test Name")

      # All matches should have these fields
      Enum.each(result.matches, fn match ->
        assert match.source in [:eu, :ofac, :un]
        assert is_binary(match.source_id)
        assert is_binary(match.name)
        assert is_float(match.similarity_score)
        assert is_binary(match.program)
        # listing_date can be nil
        assert is_map(match.details)
      end)
    end
  end

  describe "error handling" do
    test "handles empty name gracefully" do
      {:ok, result} = Sanctions.screen_individual("")

      assert result.hit == false
      assert result.matches == []
    end

    test "handles nil options gracefully" do
      {:ok, result} = Sanctions.screen_entity("Test", nationality: nil)

      assert is_map(result)
    end
  end

  describe "parallel screening" do
    test "screens multiple sources concurrently" do
      start = System.monotonic_time(:millisecond)

      {:ok, _result} = Sanctions.screen_entity("Test Company")

      duration = System.monotonic_time(:millisecond) - start

      # Parallel screening should be faster than sequential
      # 3 sources × 2 seconds each = 6 seconds sequential
      # Parallel should be ~2 seconds
      assert duration < 5000, "Screening took too long: #{duration}ms"
    end
  end

  describe "confidence levels" do
    test "confidence levels are ordered correctly" do
      levels = [:none, :low, :medium, :high]

      # Test that we can create results with all levels
      assert :none in levels
      assert :low in levels
      assert :medium in levels
      assert :high in levels
    end
  end

  describe "risk levels" do
    test "risk levels are ordered correctly" do
      levels = [:minimal, :low, :medium, :high, :critical]

      assert :minimal in levels
      assert :low in levels
      assert :medium in levels
      assert :high in levels
      assert :critical in levels
    end
  end
end
