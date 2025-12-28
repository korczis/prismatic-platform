defmodule PrismaticCzechAutocrawler.L1Pattern.QualityAssessorTest do
  @moduledoc """
  Comprehensive test suite for business entity data quality assessment.

  Tests multi-dimensional quality scoring and assessment of Czech business
  entity data across various quality criteria and metrics.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties
  alias PrismaticCzechAutocrawler.L1Pattern.QualityAssessor

  describe "assess_quality/2" do
    test "assesses high quality entity with all fields" do
      entity = %{
        "ico" => "25596641",
        "dic" => "CZ25596641",
        "name" => "Google Czech Republic s.r.o.",
        "legal_form" => "s.r.o.",
        "address" => "Václavské náměstí 1, 110 00 Praha 1",
        "phone" => "+420123456789",
        "email" => "info@google.cz",
        "website" => "https://www.google.cz"
      }

      context = %{
        validation: %{
          ico: %{valid: true, score: 1.0},
          dic: %{valid: true, score: 1.0},
          name: %{valid: true, score: 0.95},
          legal_form: %{valid: true, score: 1.0},
          address: %{valid: true, score: 0.9}
        },
        language: %{
          czech_score: 0.95,
          contains_diacritics: true
        }
      }

      result = QualityAssessor.assess_quality(entity, context)

      assert %{
               overall_score: overall,
               dimensions: dimensions,
               recommendations: recommendations
             } = result

      assert overall >= 0.9
      assert dimensions.completeness >= 0.9
      assert dimensions.validity >= 0.9
      assert dimensions.consistency >= 0.8
      assert dimensions.czech_specificity >= 0.9
      assert length(recommendations) <= 2
    end

    test "assesses medium quality entity with some missing fields" do
      entity = %{
        "ico" => "12345678",
        "name" => "Test Company s.r.o.",
        "legal_form" => "s.r.o."
      }

      context = %{
        validation: %{
          ico: %{valid: true, score: 1.0},
          name: %{valid: true, score: 0.8},
          legal_form: %{valid: true, score: 1.0}
        },
        language: %{
          czech_score: 0.7,
          contains_diacritics: false
        }
      }

      result = QualityAssessor.assess_quality(entity, context)

      assert result.overall_score >= 0.5 and result.overall_score < 0.8
      assert result.dimensions.completeness < 0.7
      assert length(result.recommendations) >= 2
      assert "add_missing_dic" in result.recommendations
      assert "add_contact_information" in result.recommendations
    end

    test "assesses low quality entity with validation errors" do
      entity = %{
        "ico" => "invalid",
        "name" => "a",
        "legal_form" => "unknown"
      }

      context = %{
        validation: %{
          ico: %{valid: false, score: 0.0, errors: ["Invalid format"]},
          name: %{valid: false, score: 0.2, warnings: ["Too short"]},
          legal_form: %{valid: false, score: 0.0, errors: ["Unknown legal form"]}
        },
        language: %{
          czech_score: 0.3,
          contains_diacritics: false
        }
      }

      result = QualityAssessor.assess_quality(entity, context)

      assert result.overall_score < 0.4
      assert result.dimensions.validity < 0.3
      assert result.dimensions.completeness < 0.5
      assert length(result.recommendations) >= 4
      assert result.quality_level == :poor
    end

    test "handles empty entity gracefully" do
      result = QualityAssessor.assess_quality(%{}, %{})

      assert result.overall_score == 0.0
      assert result.dimensions.completeness == 0.0
      assert result.quality_level == :poor
      assert "entity_empty" in result.recommendations
    end
  end

  describe "calculate_completeness_score/1" do
    test "calculates perfect completeness for all required fields" do
      entity = %{
        "ico" => "25596641",
        "dic" => "CZ25596641",
        "name" => "Complete Company s.r.o.",
        "legal_form" => "s.r.o.",
        "address" => "Complete Address 1, 110 00 Praha",
        "phone" => "+420123456789",
        "email" => "info@complete.cz"
      }

      score = QualityAssessor.calculate_completeness_score(entity)
      assert score == 1.0
    end

    test "calculates partial completeness for some fields" do
      entity = %{
        "ico" => "25596641",
        "name" => "Partial Company",
        "legal_form" => "s.r.o."
      }

      score = QualityAssessor.calculate_completeness_score(entity)
      assert score > 0.4 and score < 0.7
    end

    test "calculates zero completeness for empty entity" do
      score = QualityAssessor.calculate_completeness_score(%{})
      assert score == 0.0
    end

    test "weights critical fields higher than optional ones" do
      # Entity with only critical fields
      critical_entity = %{
        "ico" => "25596641",
        "name" => "Critical Only",
        "legal_form" => "s.r.o."
      }

      # Entity with only optional fields
      optional_entity = %{
        "phone" => "+420123456789",
        "email" => "info@optional.cz",
        "website" => "https://optional.cz"
      }

      critical_score = QualityAssessor.calculate_completeness_score(critical_entity)
      optional_score = QualityAssessor.calculate_completeness_score(optional_entity)

      assert critical_score > optional_score
    end
  end

  describe "calculate_validity_score/2" do
    test "calculates high validity score for all valid fields" do
      entity = %{"ico" => "25596641", "name" => "Valid Company"}

      context = %{
        validation: %{
          ico: %{valid: true, score: 1.0},
          name: %{valid: true, score: 0.9}
        }
      }

      score = QualityAssessor.calculate_validity_score(entity, context)
      assert score >= 0.9
    end

    test "calculates low validity score for invalid fields" do
      entity = %{"ico" => "invalid", "name" => ""}

      context = %{
        validation: %{
          ico: %{valid: false, score: 0.0},
          name: %{valid: false, score: 0.0}
        }
      }

      score = QualityAssessor.calculate_validity_score(entity, context)
      assert score == 0.0
    end

    test "handles missing validation context" do
      entity = %{"ico" => "25596641"}
      context = %{}

      score = QualityAssessor.calculate_validity_score(entity, context)
      assert score >= 0.0 and score <= 1.0
    end
  end

  describe "calculate_consistency_score/1" do
    test "calculates high consistency for matching data patterns" do
      entity = %{
        "ico" => "25596641",
        # DIČ matches IČO
        "dic" => "CZ25596641",
        "name" => "Consistent s.r.o.",
        # Legal form matches name suffix
        "legal_form" => "s.r.o."
      }

      score = QualityAssessor.calculate_consistency_score(entity)
      assert score >= 0.9
    end

    test "calculates medium consistency for minor inconsistencies" do
      entity = %{
        "ico" => "25596641",
        # DIČ doesn't match IČO
        "dic" => "CZ87654321",
        "name" => "Test Company s.r.o.",
        "legal_form" => "s.r.o."
      }

      score = QualityAssessor.calculate_consistency_score(entity)
      assert score >= 0.4 and score < 0.8
    end

    test "calculates low consistency for major inconsistencies" do
      entity = %{
        "ico" => "25596641",
        # Wrong country code
        "dic" => "SK12345678",
        "name" => "Test Company a.s.",
        # Legal form doesn't match name
        "legal_form" => "s.r.o."
      }

      score = QualityAssessor.calculate_consistency_score(entity)
      assert score < 0.5
    end
  end

  describe "calculate_czech_specificity_score/2" do
    test "calculates high Czech specificity for typical Czech entity" do
      entity = %{
        "name" => "České dráhy, a.s.",
        "legal_form" => "a.s.",
        "address" => "Nábřeží L. Svobody 1222/12, 110 00 Praha 1"
      }

      context = %{
        language: %{
          czech_score: 0.95,
          contains_diacritics: true,
          czech_words: ["české", "dráhy"]
        }
      }

      score = QualityAssessor.calculate_czech_specificity_score(entity, context)
      assert score >= 0.9
    end

    test "calculates medium specificity for international company in Czech" do
      entity = %{
        "name" => "Microsoft s.r.o.",
        "legal_form" => "s.r.o.",
        "address" => "Vyskočilova 1561/4, 140 00 Praha 4"
      }

      context = %{
        language: %{
          czech_score: 0.6,
          contains_diacritics: false,
          foreign_words: ["microsoft"]
        }
      }

      score = QualityAssessor.calculate_czech_specificity_score(entity, context)
      assert score >= 0.6 and score < 0.9
    end

    test "calculates low specificity for foreign entity" do
      entity = %{
        "name" => "Foreign LLC",
        "legal_form" => "LLC",
        "address" => "123 Foreign Street, Foreign City"
      }

      context = %{
        language: %{
          czech_score: 0.1,
          contains_diacritics: false,
          foreign_words: ["foreign", "llc"]
        }
      }

      score = QualityAssessor.calculate_czech_specificity_score(entity, context)
      assert score < 0.4
    end
  end

  describe "generate_recommendations/1" do
    test "generates relevant recommendations for incomplete entity" do
      quality_result = %{
        overall_score: 0.6,
        dimensions: %{
          completeness: 0.5,
          validity: 0.8,
          consistency: 0.7,
          czech_specificity: 0.6
        },
        missing_fields: ["dic", "address", "phone"],
        validation_errors: ["name_too_short"],
        consistency_issues: ["legal_form_name_mismatch"]
      }

      recommendations = QualityAssessor.generate_recommendations(quality_result)

      assert "add_missing_dic" in recommendations
      assert "add_missing_address" in recommendations
      assert "add_contact_information" in recommendations
      assert "fix_name_length" in recommendations
      assert "fix_legal_form_consistency" in recommendations
    end

    test "generates minimal recommendations for high quality entity" do
      quality_result = %{
        overall_score: 0.95,
        dimensions: %{
          completeness: 0.95,
          validity: 0.98,
          consistency: 0.92,
          czech_specificity: 0.93
        },
        missing_fields: ["website"],
        validation_errors: [],
        consistency_issues: []
      }

      recommendations = QualityAssessor.generate_recommendations(quality_result)

      assert length(recommendations) <= 2
      assert "add_missing_website" in recommendations
    end

    test "generates no recommendations for perfect entity" do
      quality_result = %{
        overall_score: 1.0,
        dimensions: %{
          completeness: 1.0,
          validity: 1.0,
          consistency: 1.0,
          czech_specificity: 1.0
        },
        missing_fields: [],
        validation_errors: [],
        consistency_issues: []
      }

      recommendations = QualityAssessor.generate_recommendations(quality_result)

      assert recommendations == []
    end
  end

  describe "determine_quality_level/1" do
    test "determines excellent quality level" do
      assert QualityAssessor.determine_quality_level(0.95) == :excellent
      assert QualityAssessor.determine_quality_level(1.0) == :excellent
    end

    test "determines good quality level" do
      assert QualityAssessor.determine_quality_level(0.85) == :good
      assert QualityAssessor.determine_quality_level(0.8) == :good
    end

    test "determines acceptable quality level" do
      assert QualityAssessor.determine_quality_level(0.7) == :acceptable
      assert QualityAssessor.determine_quality_level(0.6) == :acceptable
    end

    test "determines poor quality level" do
      assert QualityAssessor.determine_quality_level(0.4) == :poor
      assert QualityAssessor.determine_quality_level(0.0) == :poor
    end
  end

  # Performance tests
  @tag :benchmark
  test "quality assessment performance" do
    entity = %{
      "ico" => "25596641",
      "dic" => "CZ25596641",
      "name" => "Benchmark Test s.r.o.",
      "legal_form" => "s.r.o.",
      "address" => "Test Address 1, 110 00 Praha 1"
    }

    context = %{
      validation: %{
        ico: %{valid: true, score: 1.0},
        dic: %{valid: true, score: 1.0},
        name: %{valid: true, score: 0.9}
      },
      language: %{czech_score: 0.8}
    }

    start_time = System.monotonic_time()

    Enum.each(1..1000, fn _ ->
      QualityAssessor.assess_quality(entity, context)
    end)

    end_time = System.monotonic_time()
    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should assess 1000 entities in reasonable time
    assert duration < 1_000_000, "Quality assessment took #{duration}μs for 1000 entities"
  end

  # Property-based tests
  @tag :property
  property "quality assessment properties" do
    entity_generator =
      StreamData.fixed_map(%{
        "ico" => StreamData.string(:alphanumeric, length: 8),
        "name" => StreamData.string(:printable, min_length: 1, max_length: 100),
        "legal_form" => StreamData.member_of(["s.r.o.", "a.s.", "k.s.", "v.o.s."])
      })

    check all(entity <- entity_generator, max_runs: 50) do
      result = QualityAssessor.assess_quality(entity, %{})

      # Overall score should be between 0.0 and 1.0
      assert result.overall_score >= 0.0 and result.overall_score <= 1.0

      # All dimension scores should be between 0.0 and 1.0
      assert result.dimensions.completeness >= 0.0 and result.dimensions.completeness <= 1.0
      assert result.dimensions.validity >= 0.0 and result.dimensions.validity <= 1.0
      assert result.dimensions.consistency >= 0.0 and result.dimensions.consistency <= 1.0

      assert result.dimensions.czech_specificity >= 0.0 and
               result.dimensions.czech_specificity <= 1.0

      # Recommendations should be a list
      assert is_list(result.recommendations)

      # Quality level should be valid
      assert result.quality_level in [:excellent, :good, :acceptable, :poor]
    end
  end
end
