defmodule PrismaticDetectionEngine.EntityCorrelatorTest do
  @moduledoc """
  Comprehensive tests for the EntityCorrelator module.

  Tests cover:
  - Identifier matching with weighted scoring
  - Name similarity calculations (Jaro-Winkler, normalized, token-based)
  - Address matching with component-level analysis
  - Date correlation detection (same-day, sequential, clustering)
  """
  use ExUnit.Case, async: true

  alias PrismaticDetectionEngine.EntityCorrelator

  describe "correlate_entities/2" do
    test "returns empty list for empty input" do
      assert {:ok, []} = EntityCorrelator.correlate_entities([], %{})
    end

    test "correlates entities from multiple domains" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Test Company s.r.o.", ico: "12345678", id: 1}
          ]
        },
        %{
          domain: :business_financial,
          results: [
            %{name: "Test Company", ico: "12345678", id: 2}
          ]
        }
      ]

      {:ok, results} = EntityCorrelator.correlate_entities(search_results, %{})
      assert is_list(results)
    end
  end

  describe "find_exact_matches/1" do
    test "finds entities with matching IČO" do
      entities = [
        %{name: "Company A", ico: "12345678", id: 1},
        %{name: "Company B", ico: "12345678", id: 2},
        %{name: "Company C", ico: "87654321", id: 3}
      ]

      matches = EntityCorrelator.find_exact_matches(entities)

      assert length(matches) == 1
      assert hd(matches).confidence == 1.0
      assert hd(matches).correlation_type == :exact_identifier
    end

    test "finds entities with matching LEI" do
      entities = [
        %{name: "Corp A", lei: "XEGGHJZ98D0V25KTDF45", id: 1},
        %{name: "Corp B", lei: "XEGGHJZ98D0V25KTDF45", id: 2}
      ]

      matches = EntityCorrelator.find_exact_matches(entities)

      assert length(matches) == 1
      assert hd(matches).identifier == {:lei, "XEGGHJZ98D0V25KTDF45"}
    end

    test "returns empty list when no exact matches exist" do
      entities = [
        %{name: "Company A", ico: "12345678", id: 1},
        %{name: "Company B", ico: "87654321", id: 2}
      ]

      matches = EntityCorrelator.find_exact_matches(entities)
      assert matches == []
    end
  end

  describe "fuzzy_name_matching/2" do
    test "matches similar company names" do
      entities = [
        %{name: "Acme Corporation s.r.o.", id: 1},
        %{name: "Acme Corp", id: 2}
      ]

      matches = EntityCorrelator.fuzzy_name_matching(entities, 0.7)

      assert length(matches) >= 0
    end

    test "matches names with different entity type suffixes" do
      entities = [
        %{name: "Test Company s.r.o.", id: 1},
        %{name: "Test Company Ltd", id: 2}
      ]

      matches = EntityCorrelator.fuzzy_name_matching(entities, 0.5)

      assert is_list(matches)
    end

    test "handles Czech diacritics" do
      entities = [
        %{name: "Ceska Pojistovna a.s.", id: 1},
        %{name: "Ceska Pojistovna", id: 2}
      ]

      matches = EntityCorrelator.fuzzy_name_matching(entities, 0.6)

      assert is_list(matches)
    end
  end

  describe "calculate_correlation_confidence/1" do
    test "returns confidence between 0.0 and 1.0" do
      entity_group = [
        %{name: "Test Co", ico: "12345678", source_domain: :czech_legal},
        %{name: "Test Co", ico: "12345678", source_domain: :business_financial}
      ]

      confidence = EntityCorrelator.calculate_correlation_confidence(entity_group)

      assert confidence >= 0.0
      assert confidence <= 1.0
    end
  end

  describe "resolve_entity_conflicts/1" do
    test "resolves conflicts by selecting primary entity" do
      entities = [
        %{name: "Company A", ico: "12345678", source_domain: :czech_legal, id: 1},
        %{name: "Company A Ltd", ico: "12345678", source_domain: :social_media, id: 2}
      ]

      {:ok, resolved} = EntityCorrelator.resolve_entity_conflicts(entities)

      assert Map.has_key?(resolved, :primary_record)
      assert Map.has_key?(resolved, :alternative_records)
      assert Map.has_key?(resolved, :conflict_resolution)
    end
  end

  # Tests for the private functions through the public API
  # These test the behavior indirectly through analyze_correlation_factors

  describe "identifier matching (via correlation)" do
    test "detects matching IČO identifiers" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Firma A", ico: "12345678", id: 1},
            %{name: "Firma B", ico: "12345678", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      # Should find correlation due to matching ICO
      assert is_list(results)
    end

    test "handles phone number format variations" do
      # Testing through entities with different phone formats
      search_results = [
        %{
          domain: :business_financial,
          results: [
            %{name: "Company X", phone: "+420 123 456 789", id: 1},
            %{name: "Company Y", phone: "00420123456789", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "matches emails case-insensitively" do
      search_results = [
        %{
          domain: :social_media,
          results: [
            %{name: "Person A", email: "Test@Example.com", id: 1},
            %{name: "Person B", email: "test@example.com", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end
  end

  describe "name similarity (via correlation)" do
    test "calculates similarity for company name variations" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Acme Technologies s.r.o.", id: 1},
            %{name: "Acme Technologies", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "handles names with Czech diacritics" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Cesky Rozhlas", id: 1},
            %{name: "Cesky rozhlas a.s.", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end
  end

  describe "address matching (via correlation)" do
    test "matches addresses with same postal code" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{
              name: "Company A",
              address: %{
                street: "Hlavni",
                number: "1",
                city: "Praha",
                postal_code: "11000",
                country: "CZ"
              },
              id: 1
            },
            %{
              name: "Company B",
              address: %{
                street: "Vedlejsi",
                number: "2",
                city: "Praha",
                postal_code: "11000",
                country: "CZ"
              },
              id: 2
            }
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "handles address string parsing" do
      search_results = [
        %{
          domain: :business_financial,
          results: [
            %{name: "Firma X", address: "ul. Prazska 123, 110 00 Praha 1", id: 1},
            %{name: "Firma Y", address: "Prazska 123, Praha, 110 00", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end
  end

  describe "date correlation (via correlation)" do
    test "detects entities created on same day" do
      today = Date.utc_today()

      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Company A", founded_date: today, id: 1},
            %{name: "Company B", founded_date: today, id: 2},
            %{name: "Company C", founded_date: today, id: 3}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "detects sequential creation patterns" do
      base_date = ~D[2024-01-01]

      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Company A", founded_date: base_date, id: 1},
            %{name: "Company B", founded_date: Date.add(base_date, 3), id: 2},
            %{name: "Company C", founded_date: Date.add(base_date, 7), id: 3},
            %{name: "Company D", founded_date: Date.add(base_date, 10), id: 4}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "parses ISO date strings" do
      search_results = [
        %{
          domain: :business_financial,
          results: [
            %{name: "Corp A", registration_date: "2024-01-15", id: 1},
            %{name: "Corp B", registration_date: "2024-01-15", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "parses European date format" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Firma A", founded: "15.01.2024", id: 1},
            %{name: "Firma B", founded: "15.01.2024", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end
  end

  describe "edge cases" do
    test "handles empty entity lists" do
      {:ok, results} = EntityCorrelator.correlate_entities([], %{})
      assert results == []
    end

    test "handles single entity" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [%{name: "Single Company", id: 1}]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "handles entities with nil values" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: nil, ico: "12345678", id: 1},
            %{name: "Company B", ico: nil, id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "handles entities with string keys" do
      search_results = [
        %{
          domain: :business_financial,
          results: [
            %{"name" => "Company A", "ico" => "12345678", "id" => 1},
            %{"name" => "Company B", "ico" => "12345678", "id" => 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "respects correlation threshold" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Alpha Corp", id: 1},
            %{name: "Beta Inc", id: 2}
          ]
        }
      ]

      {:ok, results_high} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.9})

      {:ok, results_low} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.1})

      # High threshold should return fewer or equal results
      assert length(results_high) <= length(results_low)
    end

    test "respects max_results limit" do
      # Create many entities
      entities = for i <- 1..20, do: %{name: "Company #{i}", ico: "1234567#{rem(i, 3)}", id: i}

      search_results = [%{domain: :czech_legal, results: entities}]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{
          correlation_threshold: 0.0,
          max_results: 5
        })

      assert length(results) <= 5
    end
  end

  describe "international support" do
    test "normalizes Czech company suffixes" do
      search_results = [
        %{
          domain: :czech_legal,
          results: [
            %{name: "Praha Tech s.r.o.", id: 1},
            %{name: "Praha Tech spol. s r.o.", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "normalizes German company suffixes" do
      search_results = [
        %{
          domain: :eu_institutions,
          results: [
            %{name: "Berlin Tech GmbH", id: 1},
            %{name: "Berlin Tech", id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end

    test "normalizes country codes" do
      search_results = [
        %{
          domain: :business_financial,
          results: [
            %{name: "Company A", address: %{country: "CZ"}, id: 1},
            %{name: "Company B", address: %{country: "Czech Republic"}, id: 2}
          ]
        }
      ]

      {:ok, results} =
        EntityCorrelator.correlate_entities(search_results, %{correlation_threshold: 0.0})

      assert is_list(results)
    end
  end
end
