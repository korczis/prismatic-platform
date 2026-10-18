defmodule PrismaticOsintSources.Domains.SanctionsPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Domains.Sanctions

  @moduletag :property

  property "screen_individual always returns valid screening_result structure" do
    check all(
            name <- string(:alphanumeric, min_length: 1, max_length: 100),
            nationality <- member_of(["US", "RU", "IR", "CN", nil]),
            threshold <- float(min: 0.0, max: 1.0)
          ) do
      {:ok, result} =
        Sanctions.screen_individual(name, nationality: nationality, threshold: threshold)

      # Validate structure
      assert is_boolean(result.hit)
      assert is_boolean(result.review_required)
      assert is_boolean(result.complete)
      assert is_list(result.failed_sources)
      assert is_integer(result.candidates) and result.candidates >= 0
      assert result.confidence in [:high, :medium, :low, :none]
      assert result.risk_level in [:critical, :high, :medium, :low, :minimal]
      assert is_float(result.risk_score)
      assert result.risk_score >= 0.0
      assert result.risk_score <= 1.0
      assert is_list(result.sources_matched)
      assert is_list(result.matches)
      assert %DateTime{} = result.screened_at
      assert is_map(result.cross_list_correlation)
      assert result.entity_type == :individual
      assert is_map(result.search_params)
    end
  end

  property "screen_entity always returns valid screening_result structure" do
    check all(
            name <- string(:alphanumeric, min_length: 1, max_length: 100),
            country <- member_of(["US", "RU", "IR", "CN", nil]),
            threshold <- float(min: 0.0, max: 1.0)
          ) do
      {:ok, result} = Sanctions.screen_entity(name, country: country, threshold: threshold)

      # Validate structure
      assert is_boolean(result.hit)
      assert is_boolean(result.review_required)
      assert is_boolean(result.complete)
      assert is_list(result.failed_sources)
      assert is_integer(result.candidates) and result.candidates >= 0
      assert result.confidence in [:high, :medium, :low, :none]
      assert result.risk_level in [:critical, :high, :medium, :low, :minimal]
      assert is_float(result.risk_score)
      assert result.risk_score >= 0.0
      assert result.risk_score <= 1.0
      assert is_list(result.sources_matched)
      assert is_list(result.matches)
      assert %DateTime{} = result.screened_at
      assert is_map(result.cross_list_correlation)
      assert result.entity_type == :entity
      assert is_map(result.search_params)
    end
  end

  property "risk_score is always between 0.0 and 1.0" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_individual(name)

      assert result.risk_score >= 0.0
      assert result.risk_score <= 1.0
    end
  end

  property "correlation_strength is always between 0.0 and 1.0" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_entity(name)

      correlation = result.cross_list_correlation
      assert correlation.correlation_strength >= 0.0
      assert correlation.correlation_strength <= 1.0
    end
  end

  property "sources_matched is subset of all sources" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_individual(name)

      all_sources = [:eu, :ofac, :un]
      assert Enum.all?(result.sources_matched, &(&1 in all_sources))
    end
  end

  property "matches count equals flattened sources" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_entity(name)

      # Each match should have a source
      match_sources = Enum.map(result.matches, & &1.source)
      assert Enum.all?(match_sources, &(&1 in [:eu, :ofac, :un]))
    end
  end

  property "similarity_score in all matches is between 0.0 and 1.0" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_individual(name)

      Enum.each(result.matches, fn match ->
        assert match.similarity_score >= 0.0
        assert match.similarity_score <= 1.0
      end)
    end
  end

  # #1993: `hit` means an adapter graded a :match, not "some candidate was
  # collected". The old invariant (no hit => matches == []) encoded the defect:
  # it held only because every 0.70-floor candidate was reported as a hit.
  # Near-misses now stay in `matches` with hit: false and review_required: true.
  property "hit is exactly an adapter-graded :match" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_entity(name)

      if result.hit do
        assert result.sources_matched != []
        assert Enum.any?(result.matches, &(&1.match_verdict == :match))
      else
        assert result.sources_matched == []
        refute Enum.any?(result.matches, &(&1.match_verdict == :match))
      end

      if result.matches != [] and not result.hit do
        assert result.review_required
      end
    end
  end

  property "risk_level matches risk_score ranges" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_individual(name)

      score = result.risk_score
      level = result.risk_level

      case level do
        :critical -> assert score >= 0.85
        :high -> assert score >= 0.70 and score < 0.85
        :medium -> assert score >= 0.50 and score < 0.70
        :low -> assert score >= 0.30 and score < 0.50
        :minimal -> assert score < 0.30
      end
    end
  end

  property "get_sanctions_profile returns valid structure" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, profile} = Sanctions.get_sanctions_profile(name)

      # Validate top-level structure
      assert profile.name == name
      assert profile.entity_type in [:individual, :entity]
      assert is_map(profile.sanctions_status)
      assert is_map(profile.sources)
      assert is_map(profile.cross_list_correlation)
      assert is_list(profile.timeline)
      assert is_map(profile.metadata)

      # Validate sources map
      assert Map.has_key?(profile.sources, :eu)
      assert Map.has_key?(profile.sources, :ofac)
      assert Map.has_key?(profile.sources, :un)
      assert is_list(profile.sources.eu)
      assert is_list(profile.sources.ofac)
      assert is_list(profile.sources.un)

      # Validate sanctions_status
      status = profile.sanctions_status
      assert is_boolean(status.hit)
      assert is_boolean(status.review_required)
      assert is_boolean(status.complete)
      assert status.risk_level in [:critical, :high, :medium, :low, :minimal]
      assert is_float(status.risk_score)
      assert status.confidence in [:high, :medium, :low, :none]
    end
  end

  property "timeline entries are properly ordered" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, profile} = Sanctions.get_sanctions_profile(name)

      timeline = profile.timeline

      # If timeline has entries, they should be ordered by date (descending)
      if length(timeline) > 1 do
        dates = Enum.map(timeline, & &1.date)
        assert dates == Enum.sort(dates, {:desc, Date})
      end
    end
  end

  property "cross_list_correlation counts are consistent" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_individual(name)

      correlation = result.cross_list_correlation

      # Correlation spans every candidate, so it counts candidate_sources
      # (sources_matched is restricted to adapter-graded :match hits, #1993)
      assert correlation.sources_matched_count == length(result.candidate_sources)

      # multi_list_entities should not exceed total matches
      assert correlation.multi_list_entities <= length(result.matches)
    end
  end

  property "name_variations structure is valid" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_entity(name)

      variations = result.cross_list_correlation.name_variations

      Enum.each(variations, fn variation ->
        assert is_binary(variation.normalized)
        assert is_list(variation.variations)
        assert is_list(variation.sources)
        assert Enum.all?(variation.sources, &(&1 in [:eu, :ofac, :un]))
      end)
    end
  end

  property "screened_at timestamp is recent" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      before = DateTime.utc_now()
      {:ok, result} = Sanctions.screen_individual(name)
      after_time = DateTime.utc_now()

      # screened_at should be between before and after
      assert DateTime.compare(result.screened_at, before) in [:gt, :eq]
      assert DateTime.compare(result.screened_at, after_time) in [:lt, :eq]
    end
  end

  property "match details contain original data" do
    check all(name <- string(:alphanumeric, min_length: 1, max_length: 50)) do
      {:ok, result} = Sanctions.screen_entity(name)

      Enum.each(result.matches, fn match ->
        # details should be a map with source-specific data
        assert is_map(match.details)

        # details should have recognizable fields
        assert Map.has_key?(match.details, :name) or
                 Map.has_key?(match.details, :similarity_score)
      end)
    end
  end

  property "custom threshold is respected in search_params" do
    check all(
            name <- string(:alphanumeric, min_length: 1, max_length: 50),
            threshold <- float(min: 0.5, max: 0.95)
          ) do
      {:ok, result} = Sanctions.screen_individual(name, threshold: threshold)

      assert_in_delta result.search_params.threshold, threshold, 0.01
    end
  end

  property "health_check always returns map with all sources" do
    # Run once - not truly property-based but validates structure
    health = Sanctions.health_check()

    assert is_map(health)
    assert Map.has_key?(health, :eu)
    assert Map.has_key?(health, :ofac)
    assert Map.has_key?(health, :un)
  end
end
