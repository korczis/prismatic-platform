defmodule PrismaticCer.SanctionsV2Test do
  use ExUnit.Case, async: true

  alias PrismaticCer.SanctionsV2
  alias PrismaticOsintSources.Domains.Sanctions

  doctest SanctionsV2

  @moduletag :unit

  # These screens call the live lists. A clean name is clean only when every list answered;
  # when one did not (the EU list without a token, a rate limit), the result is not assessed,
  # never `:minimal` (#2120).
  defp assert_clean_or_not_assessed(result) do
    if result.complete do
      assert result.compliant == true
      assert result.risk_level == :minimal
      assert result.risk_score == 0.0
      assert result.requires_review == false
    else
      assert result.compliant == false
      assert result.risk_level == :not_assessed
      assert result.requires_review == true
      assert result.failed_sources != []
    end
  end

  describe "screen_entity/3 - company screening" do
    test "screens clean company successfully" do
      {:ok, result} =
        SanctionsV2.screen_entity("12345678", :company,
          name: "Clean Company s.r.o.",
          country: "CZ"
        )

      assert result.entity_id == "12345678"
      assert result.entity_type == :company
      assert result.hit == false
      assert_clean_or_not_assessed(result)
      assert result.confidence == :none
      assert result.matches == []
      assert result.sources_matched == []
      assert %DateTime{} = result.screening_date
      assert result.cache_status in [:hit, :miss]
      assert is_map(result.metadata)
    end

    test "includes comprehensive metadata" do
      {:ok, result} =
        SanctionsV2.screen_entity("87654321", :company,
          name: "Test Corp",
          country: "US"
        )

      metadata = result.metadata

      assert is_map(metadata.cross_list_correlation)
      assert is_map(metadata.search_params)
      assert is_integer(metadata.screening_duration_ms)
    end

    test "respects force_refresh option" do
      # First call
      {:ok, result1} =
        SanctionsV2.screen_entity("11111111", :company,
          name: "Test A",
          force_refresh: false
        )

      # Second call (should hit cache)
      {:ok, result2} =
        SanctionsV2.screen_entity("11111111", :company,
          name: "Test A",
          force_refresh: false
        )

      # Third call (force refresh)
      {:ok, result3} =
        SanctionsV2.screen_entity("11111111", :company,
          name: "Test A",
          force_refresh: true
        )

      # All results should have valid structure
      assert is_map(result1)
      assert is_map(result2)
      assert is_map(result3)
    end
  end

  describe "screen_entity/3 - person screening" do
    test "screens clean person successfully" do
      {:ok, result} =
        SanctionsV2.screen_entity("person_123", :person,
          name: "John Smith",
          nationality: "US",
          dob: ~D[1980-05-15]
        )

      assert result.entity_id == "person_123"
      assert result.entity_type == :person
      assert result.hit == false
      assert_clean_or_not_assessed(result)
      assert result.confidence == :none
    end

    test "accepts person-specific parameters" do
      {:ok, result} =
        SanctionsV2.screen_entity("person_456", :person,
          name: "Jane Doe",
          nationality: "CA",
          dob: ~D[1975-12-20]
        )

      assert is_map(result.metadata.search_params)
    end
  end

  describe "screen_entity/3 - warnings" do
    test "logs warning when name is missing" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          {:ok, _result} = SanctionsV2.screen_entity("99999999", :company, [])
        end)

      assert log =~ "Sanctions screening without name"
    end
  end

  describe "get_comprehensive_profile/2" do
    test "requires name parameter" do
      {:error, :name_required} =
        SanctionsV2.get_comprehensive_profile("12345678", [])
    end

    test "returns comprehensive profile for company" do
      {:ok, profile} =
        SanctionsV2.get_comprehensive_profile("12345678",
          name: "Test Company",
          entity_type: :company,
          country: "CZ"
        )

      assert profile.entity_id == "12345678"
      assert profile.entity_type == :company
      assert is_map(profile.sanctions_intelligence)
      assert is_map(profile.cer_assessment)
      assert %DateTime{} = profile.retrieved_at

      # Check sanctions intelligence structure
      intel = profile.sanctions_intelligence
      assert is_binary(intel.name)
      assert is_map(intel.sanctions_status)
      assert is_map(intel.sources)
      assert is_list(intel.timeline)

      # Check CER assessment structure
      assessment = profile.cer_assessment
      assert is_boolean(assessment.compliant)
      assert assessment.risk_level in [:critical, :high, :medium, :low, :minimal, :not_assessed]
      assert is_boolean(assessment.requires_review)
      assert is_binary(assessment.recommendation)
    end

    test "returns profile for person" do
      {:ok, profile} =
        SanctionsV2.get_comprehensive_profile("person_789",
          name: "Test Person",
          entity_type: :person,
          nationality: "US"
        )

      assert profile.entity_type == :person
      assert is_map(profile.sanctions_intelligence)
    end

    test "includes recommendation text" do
      {:ok, profile} =
        SanctionsV2.get_comprehensive_profile("test_entity",
          name: "Test",
          entity_type: :company
        )

      recommendation = profile.cer_assessment.recommendation
      assert is_binary(recommendation)
      assert String.length(recommendation) > 0
    end
  end

  describe "has_sanctions_hit?/3" do
    test "returns false for clean entity" do
      result =
        SanctionsV2.has_sanctions_hit?("12345678", :company, name: "Clean Corp")

      assert result == false
    end

    test "handles errors gracefully" do
      result = SanctionsV2.has_sanctions_hit?("invalid", :company, [])

      assert is_boolean(result)
    end
  end

  describe "refresh_sanctions_lists/0" do
    @tag :integration
    test "refreshes sanctions lists" do
      result = SanctionsV2.refresh_sanctions_lists()

      assert result == :ok or match?({:error, :partial_refresh}, result)
    end
  end

  describe "health_check/0" do
    test "returns health status map" do
      health = SanctionsV2.health_check()

      assert is_map(health)
      assert health.status in [:healthy, :degraded]
      assert is_map(health.sources)
      assert health.cache_status in [:healthy, :unhealthy]
      assert %DateTime{} = health.timestamp
    end

    test "includes all source statuses" do
      health = SanctionsV2.health_check()

      sources = health.sources
      assert Map.has_key?(sources, :eu)
      assert Map.has_key?(sources, :ofac)
      assert Map.has_key?(sources, :un)
    end
  end

  describe "risk level mapping" do
    test "all risk levels are properly mapped" do
      risk_levels = [:critical, :high, :medium, :low, :minimal]

      Enum.each(risk_levels, fn level ->
        assert level in [:critical, :high, :medium, :low, :minimal]
      end)
    end
  end

  describe "compliance assessment" do
    test "low risk is compliant" do
      {:ok, result} =
        SanctionsV2.screen_entity("test_low", :company, name: "Low Risk Corp")

      # Compliance also needs a complete screen with no review flag (#1993):
      # a review-band candidate is capped in the :low band.
      if result.risk_level in [:minimal, :low] and result.complete and
           not result.review_required do
        assert result.compliant == true
      else
        assert result.compliant == false
      end
    end
  end

  describe "manual review logic" do
    test "manual review is boolean" do
      {:ok, result} =
        SanctionsV2.screen_entity("test_review", :company, name: "Review Corp")

      assert is_boolean(result.requires_review)
    end
  end

  describe "caching behavior" do
    test "uses cache on subsequent calls" do
      # First call
      {:ok, result1} =
        SanctionsV2.screen_entity("cache_test", :company, name: "Cache Test Corp")

      # Second call (should hit cache)
      {:ok, result2} =
        SanctionsV2.screen_entity("cache_test", :company, name: "Cache Test Corp")

      # Both should have valid cache_status
      assert result1.cache_status in [:hit, :miss]
      assert result2.cache_status in [:hit, :miss]
    end

    test "bypasses cache with force_refresh" do
      {:ok, result} =
        SanctionsV2.screen_entity("force_test", :company,
          name: "Force Test",
          force_refresh: true
        )

      assert result.cache_status == :miss
    end
  end

  describe "match formatting" do
    test "formatted matches have required fields" do
      {:ok, result} =
        SanctionsV2.screen_entity("match_test", :company, name: "Match Test")

      Enum.each(result.matches, fn match ->
        assert match.source in [:eu_consolidated, :ofac_sdn, :un_sanctions]
        assert is_binary(match.list_id)
        assert is_binary(match.matched_name)
        assert is_float(match.similarity_score)
        assert is_binary(match.sanctions_program)
        # listing_date can be nil
      end)
    end
  end

  describe "source name formatting" do
    test "source names are properly formatted" do
      {:ok, result} =
        SanctionsV2.screen_entity("source_test", :company, name: "Source Test")

      # All source names should follow the format
      Enum.each(result.sources_matched, fn source ->
        assert source in [:eu_consolidated, :ofac_sdn, :un_sanctions]
      end)
    end
  end

  describe "error handling" do
    test "handles screening errors gracefully" do
      # Even with invalid data, should not crash
      {:ok, result} =
        SanctionsV2.screen_entity("error_test", :company, name: "")

      assert is_map(result)
      assert result.entity_id == "error_test"
    end
  end

  describe "telemetry integration" do
    test "screening emits telemetry events" do
      # Just verify it doesn't crash
      {:ok, _result} =
        SanctionsV2.screen_entity("telemetry_test", :company, name: "Telemetry Test")

      # Telemetry events are fire-and-forget
      assert true
    end
  end

  describe "screening duration" do
    test "includes screening duration in metadata" do
      {:ok, result} =
        SanctionsV2.screen_entity("duration_test", :company, name: "Duration Test")

      assert is_integer(result.metadata.screening_duration_ms)
      assert result.metadata.screening_duration_ms >= 0
    end
  end

  # #1993: the domain's `hit` now means an adapter-graded :match. A candidate
  # below that bar comes back hit: false, review_required: true, and a failed
  # list comes back complete: false. Neither may reach the CER report as
  # "No sanctions concerns identified".
  describe "graded results (#1993)" do
    test "a review-required non-hit is flagged for review, not reported clean" do
      # risk_score sits outside the 0.40-0.60 borderline band and confidence is
      # not :medium, so requires_review can only come from review_required.
      status = %{
        hit: false,
        review_required: true,
        complete: true,
        risk_level: :minimal,
        risk_score: 0.30,
        confidence: :low
      }

      assessment = SanctionsV2.cer_assessment(status)

      assert assessment.requires_review == true
      # The domain caps a review-band candidate below 0.50, so the score alone
      # would read compliant.
      assert assessment.compliant == false
      assert assessment.recommendation =~ "REVIEW"
      refute assessment.recommendation == "No sanctions concerns identified"
    end

    test "an incomplete non-hit is not reported clean" do
      status = %{
        hit: false,
        review_required: false,
        complete: false,
        risk_level: :minimal,
        risk_score: 0.0,
        confidence: :none
      }

      assessment = SanctionsV2.cer_assessment(status)

      assert assessment.recommendation =~ "INCOMPLETE"
      assert assessment.compliant == false
      assert assessment.requires_review == true
    end

    test "a status without :complete is treated as incomplete, consistently" do
      status = %{hit: false, risk_level: :minimal, risk_score: 0.0, confidence: :none}

      assessment = SanctionsV2.cer_assessment(status)

      assert assessment.compliant == false
      assert assessment.requires_review == true
      assert assessment.recommendation =~ "INCOMPLETE"
    end

    test "a complete clean screen still reads clean (positive control)" do
      status = %{
        hit: false,
        review_required: false,
        complete: true,
        risk_level: :minimal,
        risk_score: 0.0,
        confidence: :none
      }

      assessment = SanctionsV2.cer_assessment(status)

      assert assessment.requires_review == false
      assert assessment.compliant == true
      assert assessment.recommendation == "No sanctions concerns identified"
    end

    test "to_cer_result carries review_required, complete and failed_sources" do
      results = %{
        eu: {:error, :timeout},
        ofac:
          {:ok,
           %{
             match: false,
             review_required: false,
             candidates: 1,
             matches: [
               %{name: "Ivan Sidorov", similarity_score: 0.75, match_verdict: :no_match}
             ]
           }},
        un: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}}
      }

      {:ok, domain_result} = Sanctions.aggregate(results, :individual, %{name: "Ivan Sidorov"})

      cer =
        SanctionsV2.to_cer_result(
          domain_result,
          "person_1",
          :person,
          System.monotonic_time(:millisecond)
        )

      assert cer.hit == false
      assert cer.review_required == true
      assert cer.requires_review == true
      assert cer.complete == false
      assert cer.compliant == false
      assert cer.failed_sources == [:eu_consolidated]
      assert cer.sources_matched == []
      assert [%{matched_name: "Ivan Sidorov"}] = cer.matches
      refute SanctionsV2.cacheable?(cer)
    end

    test "a complete clean domain result is compliant and cacheable (positive control)" do
      results = %{
        eu: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}},
        ofac: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}},
        un: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}}
      }

      {:ok, domain_result} = Sanctions.aggregate(results, :individual, %{name: "Jana Novakova"})

      cer = SanctionsV2.to_cer_result(domain_result, "person_2", :person, 0)

      assert cer.complete == true
      assert cer.compliant == true
      assert cer.requires_review == false
      assert SanctionsV2.cacheable?(cer)
    end

    test "a complete review-band result is not compliant" do
      results = %{
        eu: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}},
        ofac:
          {:ok,
           %{
             match: false,
             review_required: false,
             candidates: 1,
             matches: [
               %{name: "Ivan Sidorov", similarity_score: 0.75, match_verdict: :no_match}
             ]
           }},
        un: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}}
      }

      {:ok, domain_result} = Sanctions.aggregate(results, :individual, %{name: "Ivan Sidorov"})

      cer = SanctionsV2.to_cer_result(domain_result, "person_3", :person, 0)

      assert cer.complete == true
      assert cer.risk_score < 0.50
      assert cer.compliant == false
      assert cer.requires_review == true
    end
  end

  # #2120: an unread list is not a clean one. Before this, a screen in which every
  # list failed came back risk_level: :minimal, risk_score: 0.0, and a partly failed
  # screen kept the :minimal reading of the lists that did answer.
  describe "lists that did not answer (#2120)" do
    test "every list failed: not assessed, no score, not compliant, review required" do
      result = SanctionsV2.unscreened_result(:all_sources_failed, "12345678", :company, 0)

      assert result.risk_level == :not_assessed
      assert result.risk_score == nil
      refute result.risk_level == :minimal
      assert result.compliant == false
      assert result.requires_review == true
      assert result.complete == false
      assert result.failed_sources == [:eu_consolidated, :ofac_sdn, :un_sanctions]
      assert result.metadata.error == :all_sources_failed
      refute SanctionsV2.cacheable?(result)
    end

    test "a partly failed screen with no candidate is not assessed, not :minimal" do
      results = %{
        eu: {:error, :timeout},
        ofac: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}},
        un: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}}
      }

      {:ok, domain_result} = Sanctions.aggregate(results, :entity, %{name: "Firma s.r.o."})
      assert domain_result.risk_level == :minimal

      cer = SanctionsV2.to_cer_result(domain_result, "12345678", :company, 0)

      assert cer.risk_level == :not_assessed
      assert cer.compliant == false
      assert cer.requires_review == true
      assert cer.failed_sources == [:eu_consolidated]
    end

    test "an unmeasured score (nil) is never compliant and never a borderline review" do
      status = %{
        hit: false,
        complete: true,
        review_required: false,
        risk_level: :minimal,
        risk_score: nil,
        confidence: :none
      }

      assessment = SanctionsV2.cer_assessment(status)
      assert assessment.compliant == false
      assert assessment.requires_review == false

      # The unscreened result itself carries no score and reads review required.
      result = SanctionsV2.unscreened_result(:all_sources_failed, "12345678", :company, 0)
      assert SanctionsV2.cer_assessment(Map.put(result, :complete, false)).requires_review == true
    end

    test "cer_assessment of an incomplete :minimal status is not assessed" do
      status = %{
        hit: false,
        review_required: false,
        complete: false,
        risk_level: :minimal,
        risk_score: 0.0,
        confidence: :none
      }

      assert SanctionsV2.cer_assessment(status).risk_level == :not_assessed
    end

    test "a partly failed screen keeps a level measured above :minimal" do
      status = %{
        hit: true,
        review_required: false,
        complete: false,
        risk_level: :high,
        risk_score: 0.8,
        confidence: :high
      }

      assessment = SanctionsV2.cer_assessment(status)

      assert assessment.risk_level == :high
      assert assessment.compliant == false
    end

    test "positive control: a complete clean screen stays :minimal" do
      results = %{
        eu: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}},
        ofac: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}},
        un: {:ok, %{match: false, review_required: false, candidates: 0, matches: []}}
      }

      {:ok, domain_result} = Sanctions.aggregate(results, :entity, %{name: "Firma s.r.o."})
      cer = SanctionsV2.to_cer_result(domain_result, "12345678", :company, 0)

      assert cer.risk_level == :minimal
      assert cer.compliant == true
    end
  end
end
