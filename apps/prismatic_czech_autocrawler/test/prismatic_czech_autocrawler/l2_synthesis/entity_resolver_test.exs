defmodule PrismaticCzechAutocrawler.L2Synthesis.EntityResolverTest do
  @moduledoc """
  Comprehensive test suite for entity resolution and deduplication.

  Tests intelligent merging and resolution of Czech business entities
  from multiple registry sources with sophisticated similarity matching.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties
  alias PrismaticCzechAutocrawler.L2Synthesis.EntityResolver

  describe "resolve_entities/2" do
    test "resolves identical entities from different sources" do
      entities = [
        %{
          "ico" => "25596641",
          "name" => "Google Czech Republic s.r.o.",
          "source" => "ares",
          "legal_form" => "s.r.o."
        },
        %{
          "ico" => "25596641",
          "name" => "Google Czech Republic s.r.o.",
          "source" => "justice",
          "address" => "Václavské náměstí 1, 110 00 Praha 1"
        }
      ]

      opts = %{
        similarity_threshold: 0.85,
        merge_strategy: :intelligent
      }

      assert {:ok, result} = EntityResolver.resolve_entities(entities, opts)

      assert length(result.resolved_entities) == 1
      resolved = List.first(result.resolved_entities)

      assert resolved["ico"] == "25596641"
      assert resolved["name"] == "Google Czech Republic s.r.o."
      assert resolved["sources"] == ["ares", "justice"]
      assert resolved["address"] == "Václavské náměstí 1, 110 00 Praha 1"
      assert result.statistics.duplicates_found == 1
      assert result.statistics.merge_operations == 1
    end

    test "resolves similar entities with name variations" do
      entities = [
        %{
          "ico" => "12345678",
          "name" => "Test Company s.r.o.",
          "source" => "ares"
        },
        %{
          "ico" => "12345678",
          # Minor formatting difference
          "name" => "Test Company, s.r.o.",
          "source" => "justice",
          "address" => "Test Address 1"
        },
        %{
          "ico" => "12345678",
          # Case difference
          "name" => "TEST COMPANY S.R.O.",
          "source" => "cuzk"
        }
      ]

      opts = %{similarity_threshold: 0.8}

      assert {:ok, result} = EntityResolver.resolve_entities(entities, opts)

      assert length(result.resolved_entities) == 1
      resolved = List.first(result.resolved_entities)

      assert resolved["ico"] == "12345678"
      assert resolved["sources"] == ["ares", "justice", "cuzk"]
      assert resolved["address"] == "Test Address 1"
      assert result.statistics.duplicates_found == 2
    end

    test "keeps different entities separate when below threshold" do
      entities = [
        %{
          "ico" => "11111111",
          "name" => "First Company s.r.o.",
          "source" => "ares"
        },
        %{
          "ico" => "22222222",
          "name" => "Second Company a.s.",
          "source" => "justice"
        },
        %{
          "ico" => "33333333",
          "name" => "Third Corporation LLC",
          "source" => "external"
        }
      ]

      opts = %{similarity_threshold: 0.85}

      assert {:ok, result} = EntityResolver.resolve_entities(entities, opts)

      assert length(result.resolved_entities) == 3
      assert result.statistics.duplicates_found == 0
      assert result.statistics.merge_operations == 0
    end

    test "handles entities with missing critical data" do
      entities = [
        %{
          "ico" => "12345678",
          "name" => "Complete Company s.r.o.",
          "dic" => "CZ12345678",
          "address" => "Complete Address"
        },
        %{
          "ico" => "12345678",
          # Missing name - should still match on IČO
          "dic" => "CZ12345678"
        },
        %{
          "name" => "Complete Company s.r.o.",
          # Missing IČO - should match on name
          "dic" => "CZ12345678"
        }
      ]

      opts = %{
        similarity_threshold: 0.7,
        allow_partial_matches: true
      }

      assert {:ok, result} = EntityResolver.resolve_entities(entities, opts)

      assert length(result.resolved_entities) == 1
      resolved = List.first(result.resolved_entities)

      assert resolved["ico"] == "12345678"
      assert resolved["name"] == "Complete Company s.r.o."
      assert resolved["address"] == "Complete Address"
      assert result.statistics.partial_matches == 2
    end

    test "applies different merge strategies correctly" do
      entities = [
        %{
          "ico" => "11111111",
          "name" => "Old Name s.r.o.",
          "founded" => "1990",
          "timestamp" => ~N[2023-01-01 10:00:00]
        },
        %{
          "ico" => "11111111",
          "name" => "New Name s.r.o.",
          "founded" => "1990",
          "timestamp" => ~N[2024-01-01 10:00:00]
        }
      ]

      # Test :latest_wins strategy
      opts_latest = %{merge_strategy: :latest_wins}
      {:ok, result_latest} = EntityResolver.resolve_entities(entities, opts_latest)
      resolved_latest = List.first(result_latest.resolved_entities)
      assert resolved_latest["name"] == "New Name s.r.o."

      # Test :first_wins strategy
      opts_first = %{merge_strategy: :first_wins}
      {:ok, result_first} = EntityResolver.resolve_entities(entities, opts_first)
      resolved_first = List.first(result_first.resolved_entities)
      assert resolved_first["name"] == "Old Name s.r.o."

      # Test :intelligent strategy (should choose most complete/reliable)
      opts_intelligent = %{merge_strategy: :intelligent}
      {:ok, result_intelligent} = EntityResolver.resolve_entities(entities, opts_intelligent)
      resolved_intelligent = List.first(result_intelligent.resolved_entities)
      # Intelligent strategy should consider multiple factors
      assert is_binary(resolved_intelligent["name"])
    end
  end

  describe "calculate_similarity/2" do
    test "calculates high similarity for identical entities" do
      entity1 = %{
        "ico" => "25596641",
        "name" => "Google Czech Republic s.r.o.",
        "dic" => "CZ25596641"
      }

      entity2 = %{
        "ico" => "25596641",
        "name" => "Google Czech Republic s.r.o.",
        "dic" => "CZ25596641"
      }

      similarity = EntityResolver.calculate_similarity(entity1, entity2)
      assert similarity >= 0.95
    end

    test "calculates medium similarity for similar but not identical entities" do
      entity1 = %{
        "ico" => "12345678",
        "name" => "Test Company s.r.o.",
        "address" => "Old Address"
      }

      entity2 = %{
        "ico" => "12345678",
        # Minor formatting difference
        "name" => "Test Company, s.r.o.",
        # Different address
        "address" => "New Address"
      }

      similarity = EntityResolver.calculate_similarity(entity1, entity2)
      assert similarity >= 0.7 and similarity < 0.9
    end

    test "calculates low similarity for different entities" do
      entity1 = %{
        "ico" => "11111111",
        "name" => "First Company s.r.o."
      }

      entity2 = %{
        "ico" => "22222222",
        "name" => "Second Company a.s."
      }

      similarity = EntityResolver.calculate_similarity(entity1, entity2)
      assert similarity < 0.3
    end

    test "handles entities with different field sets" do
      entity1 = %{
        "ico" => "12345678",
        "name" => "Test Company"
      }

      entity2 = %{
        "ico" => "12345678",
        "address" => "Test Address",
        "phone" => "+420123456789"
        # Missing name field
      }

      similarity = EntityResolver.calculate_similarity(entity1, entity2)
      # Should match on IČO despite missing fields
      assert similarity >= 0.5
    end
  end

  describe "merge_entities/3" do
    test "merges entities using intelligent strategy" do
      primary = %{
        "ico" => "12345678",
        "name" => "Primary Name",
        "founded" => "1990",
        "quality_score" => 0.9
      }

      secondary = %{
        "ico" => "12345678",
        "name" => "Secondary Name",
        "address" => "Secondary Address",
        "phone" => "+420123456789",
        "quality_score" => 0.7
      }

      opts = %{merge_strategy: :intelligent}

      result = EntityResolver.merge_entities(primary, secondary, opts)

      # Should keep primary name (higher quality) but add missing fields
      assert result["name"] == "Primary Name"
      assert result["address"] == "Secondary Address"
      assert result["phone"] == "+420123456789"
      assert result["founded"] == "1990"
      assert "merge_history" in Map.keys(result)
    end

    test "merges entities using latest_wins strategy" do
      primary = %{
        "ico" => "12345678",
        "name" => "Old Name",
        "timestamp" => ~N[2023-01-01 10:00:00]
      }

      secondary = %{
        "ico" => "12345678",
        "name" => "New Name",
        "timestamp" => ~N[2024-01-01 10:00:00]
      }

      opts = %{merge_strategy: :latest_wins}

      result = EntityResolver.merge_entities(primary, secondary, opts)

      assert result["name"] == "New Name"
      assert result["timestamp"] == ~N[2024-01-01 10:00:00]
    end

    test "handles conflicting data appropriately" do
      primary = %{
        "ico" => "12345678",
        "name" => "Correct Name s.r.o.",
        "legal_form" => "s.r.o.",
        "founded" => "1990"
      }

      secondary = %{
        "ico" => "12345678",
        "name" => "Wrong Name a.s.",
        "legal_form" => "a.s.",
        "founded" => "1995"
      }

      opts = %{
        merge_strategy: :intelligent,
        conflict_resolution: :primary_wins
      }

      result = EntityResolver.merge_entities(primary, secondary, opts)

      assert result["name"] == "Correct Name s.r.o."
      assert result["legal_form"] == "s.r.o."
      assert result["founded"] == "1990"
      # Three conflicting fields
      assert result["conflicts"] |> length() >= 3
    end
  end

  describe "detect_duplicates/2" do
    test "detects duplicates in entity list" do
      entities = [
        %{"ico" => "11111111", "name" => "Company One"},
        %{"ico" => "22222222", "name" => "Company Two"},
        # Duplicate
        %{"ico" => "11111111", "name" => "Company One"},
        %{"ico" => "33333333", "name" => "Company Three"},
        # Similar
        %{"ico" => "22222222", "name" => "Company Two Ltd"}
      ]

      opts = %{similarity_threshold: 0.8}

      duplicates = EntityResolver.detect_duplicates(entities, opts)

      # Two duplicate groups
      assert length(duplicates) == 2

      # Find group with ico "11111111"
      group1 =
        Enum.find(duplicates, fn group ->
          Enum.any?(group, &(&1["ico"] == "11111111"))
        end)

      assert length(group1) == 2

      # Find group with ico "22222222"
      group2 =
        Enum.find(duplicates, fn group ->
          Enum.any?(group, &(&1["ico"] == "22222222"))
        end)

      assert length(group2) == 2
    end

    test "returns empty list when no duplicates found" do
      entities = [
        %{"ico" => "11111111", "name" => "Company One"},
        %{"ico" => "22222222", "name" => "Company Two"},
        %{"ico" => "33333333", "name" => "Company Three"}
      ]

      opts = %{similarity_threshold: 0.85}

      duplicates = EntityResolver.detect_duplicates(entities, opts)

      assert duplicates == []
    end
  end

  describe "normalize_entity/1" do
    test "normalizes entity fields for comparison" do
      entity = %{
        "ico" => " 25596641 ",
        "name" => "  GOOGLE CZECH REPUBLIC S.R.O.  ",
        "dic" => "cz25596641",
        "legal_form" => "SPOLEČNOST S RUČENÍM OMEZENÝM"
      }

      normalized = EntityResolver.normalize_entity(entity)

      assert normalized["ico"] == "25596641"
      assert normalized["name"] == "google czech republic s.r.o."
      assert normalized["dic"] == "CZ25596641"
      assert normalized["legal_form"] == "s.r.o."
    end

    test "handles missing or nil fields" do
      entity = %{
        "ico" => "12345678",
        "name" => nil,
        "address" => ""
      }

      normalized = EntityResolver.normalize_entity(entity)

      assert normalized["ico"] == "12345678"
      assert is_nil(normalized["name"])
      assert normalized["address"] == ""
    end
  end

  describe "calculate_entity_quality/1" do
    test "calculates high quality for complete entity" do
      entity = %{
        "ico" => "25596641",
        "dic" => "CZ25596641",
        "name" => "Google Czech Republic s.r.o.",
        "legal_form" => "s.r.o.",
        "address" => "Václavské náměstí 1, 110 00 Praha 1",
        "phone" => "+420123456789",
        "email" => "info@google.cz"
      }

      quality = EntityResolver.calculate_entity_quality(entity)

      assert quality >= 0.9
    end

    test "calculates medium quality for partial entity" do
      entity = %{
        "ico" => "12345678",
        "name" => "Test Company",
        "legal_form" => "s.r.o."
      }

      quality = EntityResolver.calculate_entity_quality(entity)

      assert quality >= 0.5 and quality < 0.8
    end

    test "calculates low quality for minimal entity" do
      entity = %{
        "ico" => "12345678"
      }

      quality = EntityResolver.calculate_entity_quality(entity)

      assert quality < 0.4
    end
  end

  # Performance tests
  @tag :benchmark
  test "entity resolution performance with large dataset" do
    # Generate 1000 entities with some duplicates
    entities =
      Enum.map(1..1000, fn i ->
        ico = rem(i, 100) |> to_string() |> String.pad_leading(8, "0")

        %{
          "ico" => ico,
          "name" => "Company #{i} s.r.o.",
          "source" => Enum.random(["ares", "justice", "cuzk"])
        }
      end)

    opts = %{similarity_threshold: 0.85}

    start_time = System.monotonic_time()
    {:ok, _result} = EntityResolver.resolve_entities(entities, opts)
    end_time = System.monotonic_time()

    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should resolve 1000 entities in reasonable time
    assert duration < 10_000_000, "Entity resolution took #{duration}μs for 1000 entities"
  end

  # Property-based tests
  @tag :property
  property "entity resolution properties" do
    entity_generator =
      StreamData.fixed_map(%{
        "ico" => StreamData.string(:alphanumeric, length: 8),
        "name" => StreamData.string(:printable, min_length: 5, max_length: 50),
        "source" => StreamData.member_of(["ares", "justice", "cuzk"])
      })

    entities_generator = StreamData.list_of(entity_generator, min_length: 1, max_length: 20)

    check all(entities <- entities_generator, max_runs: 20) do
      opts = %{similarity_threshold: 0.85}
      {:ok, result} = EntityResolver.resolve_entities(entities, opts)

      # Result should have all required fields
      assert is_map(result)
      assert Map.has_key?(result, :resolved_entities)
      assert Map.has_key?(result, :statistics)

      # Resolved entities should be a list
      assert is_list(result.resolved_entities)

      # Should not have more resolved entities than input entities
      assert length(result.resolved_entities) <= length(entities)

      # Statistics should be valid
      assert is_map(result.statistics)
      assert result.statistics.input_count == length(entities)
      assert result.statistics.output_count == length(result.resolved_entities)
    end
  end

  # Error handling tests
  describe "error handling" do
    test "handles empty entity list" do
      assert {:ok, result} = EntityResolver.resolve_entities([], %{})
      assert result.resolved_entities == []
      assert result.statistics.input_count == 0
    end

    test "handles invalid similarity threshold" do
      entities = [%{"ico" => "12345678", "name" => "Test"}]

      assert {:error, reason} =
               EntityResolver.resolve_entities(entities, %{similarity_threshold: 1.5})

      assert reason =~ "Invalid similarity threshold"

      assert {:error, reason} =
               EntityResolver.resolve_entities(entities, %{similarity_threshold: -0.1})

      assert reason =~ "Invalid similarity threshold"
    end

    test "handles invalid merge strategy" do
      entities = [%{"ico" => "12345678", "name" => "Test"}]

      assert {:error, reason} =
               EntityResolver.resolve_entities(entities, %{merge_strategy: :invalid})

      assert reason =~ "Invalid merge strategy"
    end

    test "handles malformed entities gracefully" do
      malformed_entities = [
        %{"ico" => "12345678", "name" => "Good Entity"},
        # Empty entity
        %{},
        # No standard fields
        %{"random_field" => "random_value"},
        # Nil entity
        nil
      ]

      opts = %{
        similarity_threshold: 0.8,
        skip_malformed: true
      }

      assert {:ok, result} = EntityResolver.resolve_entities(malformed_entities, opts)
      # At least the good entity
      assert length(result.resolved_entities) >= 1
      assert result.statistics.malformed_count >= 2
    end
  end
end
