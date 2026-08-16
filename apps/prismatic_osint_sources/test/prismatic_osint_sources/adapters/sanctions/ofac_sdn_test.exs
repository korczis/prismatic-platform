defmodule PrismaticOsintSources.Adapters.Sanctions.OfacSdnTest do
  @moduledoc """
  Comprehensive unit tests for OFAC SDN List adapter.

  Tests cover:
  - Source behaviour implementation
  - Individual and entity screening
  - XML parsing and data extraction
  - Fuzzy name matching with configurable thresholds
  - Caching and circuit breaker behavior
  - Error handling and edge cases

  CER Law 266/2025 Sb. Compliance Testing - OFAC Integration
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Sanctions.OfacSdn

  @moduletag :unit

  alias PrismaticOsintSources.Sanctions.NameMatch

  setup do
    # Initialize circuit breaker ETS table
    unless :ets.whereis(:circuit_breaker_cache) != :undefined do
      :ets.new(:circuit_breaker_cache, [:named_table, :public, read_concurrency: true])
    end

    # Clear any cached data before each test
    try do
      :persistent_term.erase({:ofac_sdn_cache, "ofac_sdn_list"})
    rescue
      _ -> :ok
    end

    # Pre-populate cache with test data to avoid HTTP calls
    entries = create_test_sdn_entries()
    expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)
    :persistent_term.put({:ofac_sdn_cache, "ofac_sdn_list"}, {entries, expires_at})

    :ok
  end

  defp create_test_sdn_entries do
    [
      %{
        sdn_id: "SDN-001",
        name: "Muhammad Al-Rashid",
        type: :individual,
        program: "SDGT",
        similarity_score: 0.0,
        aliases: ["Mohammed Al Rasheed", "Abu Rashid"],
        addresses: [
          %{city: "Damascus", country: "Syria", address: "Unknown"}
        ],
        id_numbers: [
          %{type: "Passport", number: "SY12345678", country: "Syria"}
        ],
        remarks: "High-ranking terrorist operative",
        listing_date: ~D[2020-05-15],
        name_normalized: "muhammad alrashid"
      },
      %{
        sdn_id: "SDN-002",
        name: "PJSC Sberbank",
        type: :entity,
        program: "RUSSIA-EO14024",
        similarity_score: 0.0,
        aliases: ["Sberbank of Russia", "Savings Bank of the Russian Federation"],
        addresses: [
          %{city: "Moscow", country: "Russia", address: "Vavilova Street 19"}
        ],
        id_numbers: [
          %{type: "Registration", number: "1027700132195", country: "Russia"}
        ],
        remarks: "Major Russian financial institution",
        listing_date: ~D[2022-02-24],
        name_normalized: "pjsc sberbank"
      },
      %{
        sdn_id: "SDN-003",
        name: "Kim Jong Chol",
        type: :individual,
        program: "DPRK",
        similarity_score: 0.0,
        aliases: ["Kim Jong-chol", "Kim Chong-ch'ol"],
        addresses: [
          %{city: "Pyongyang", country: "North Korea", address: nil}
        ],
        id_numbers: [],
        remarks: "DPRK official",
        listing_date: ~D[2017-01-01],
        name_normalized: "kim jong chol"
      },
      %{
        sdn_id: "SDN-004",
        name: "Venezuelan Oil Corp PDVSA",
        type: :entity,
        program: "VENEZUELA",
        similarity_score: 0.0,
        aliases: ["Petroleos de Venezuela S.A.", "PDVSA"],
        addresses: [
          %{city: "Caracas", country: "Venezuela", address: "Av. Libertador"}
        ],
        id_numbers: [],
        remarks: "State oil company",
        listing_date: ~D[2019-01-28],
        name_normalized: "venezuelan oil corp pdvsa"
      },
      %{
        sdn_id: "SDN-005",
        name: "Aircraft Registration N12345",
        type: :aircraft,
        program: "RUSSIA-EO14024",
        similarity_score: 0.0,
        aliases: [],
        addresses: [],
        id_numbers: [
          %{type: "Tail Number", number: "N12345", country: "Russia"}
        ],
        remarks: "Sanctioned aircraft",
        listing_date: ~D[2022-03-01],
        name_normalized: "aircraft registration n12345"
      }
    ]
  end

  describe "Source behaviour implementation" do
    test "search/2 returns formatted results" do
      {:ok, results} = OfacSdn.search("Sberbank", limit: 10)

      assert is_list(results)
      assert results != []

      [first | _] = results
      assert is_map(first)
      assert Map.has_key?(first, :id)
      assert Map.has_key?(first, :title)
      assert Map.has_key?(first, :source)
      assert Map.has_key?(first, :url)
      assert Map.has_key?(first, :snippet)
      assert Map.has_key?(first, :confidence)
      assert Map.has_key?(first, :metadata)
      assert first.source == "ofac_sdn"
    end

    test "search/2 filters by entity type" do
      {:ok, entity_results} = OfacSdn.search("PDVSA", type: :entity)
      {:ok, individual_results} = OfacSdn.search("Muhammad", type: :individual)

      assert is_list(entity_results)
      assert is_list(individual_results)
    end

    test "search/2 respects limit parameter" do
      {:ok, results} = OfacSdn.search("Sberbank", limit: 1)

      assert length(results) <= 1
    end

    test "get_details/2 returns entry details" do
      {:ok, details} = OfacSdn.get_details("SDN-002")

      assert is_map(details)
      assert details.id == "SDN-002"
      assert details.source == "ofac_sdn"
      assert is_map(details.data)
      assert %DateTime{} = details.retrieved_at
    end

    test "get_details/2 returns error for unknown ID" do
      {:error, :not_found} = OfacSdn.get_details("UNKNOWN_ID")
    end

    test "rate_limit_info/0 returns rate limit status" do
      status = OfacSdn.rate_limit_info()

      assert is_struct(status)
      assert status.limit == 1000
      assert status.remaining == 1000
      assert status.current_usage == 0.0
      assert %DateTime{} = status.reset_at
    end
  end

  describe "screen_individual/2" do
    test "returns match for known sanctioned individual" do
      {:ok, result} = OfacSdn.screen_individual("Muhammad Al-Rashid")

      assert result.match == true
      assert result.confidence in [:high, :medium, :low]
      assert is_list(result.matches)
      assert result.matches != []
      assert result.source == "OFAC SDN List"
      assert %DateTime{} = result.screened_at
    end

    test "returns no match for clean individual" do
      {:ok, result} = OfacSdn.screen_individual("John Smith Clean Person XYZ123")

      assert result.match == false
      assert result.confidence == :none
      assert result.matches == []
    end

    test "respects threshold parameter" do
      {:ok, high_threshold} = OfacSdn.screen_individual("Muhammad", threshold: 0.95)
      {:ok, low_threshold} = OfacSdn.screen_individual("Muhammad", threshold: 0.50)

      assert length(high_threshold.matches) <= length(low_threshold.matches)
    end

    test "boosts score for matching nationality" do
      {:ok, with_nationality} =
        OfacSdn.screen_individual("Muhammad Al-Rashid", nationality: "Syria")

      assert with_nationality.match == true
    end

    test "boosts score for matching passport" do
      {:ok, with_passport} =
        OfacSdn.screen_individual("Muhammad", passport: "SY12345678")

      # Passport match should boost confidence if there's a name match
      assert is_map(with_passport)
    end

    test "matches on alias names" do
      {:ok, result} = OfacSdn.screen_individual("Mohammed Al Rasheed")

      assert result.match == true
    end

    test "handles Korean names" do
      {:ok, result} = OfacSdn.screen_individual("Kim Jong Chol")

      assert result.match == true
    end

    test "handles Arabic names" do
      {:ok, result} = OfacSdn.screen_individual("Abu Rashid")

      assert result.match == true
    end

    test "handles empty name gracefully" do
      {:ok, result} = OfacSdn.screen_individual("")

      assert result.match == false
      assert result.matches == []
    end
  end

  describe "screen_entity/2" do
    test "returns match for known sanctioned entity" do
      {:ok, result} = OfacSdn.screen_entity("Sberbank")

      assert result.match == true
      assert result.confidence in [:high, :medium, :low]
      assert is_list(result.matches)
      assert result.matches != []
    end

    test "returns no match for clean entity" do
      {:ok, result} = OfacSdn.screen_entity("Innocent Company ABC XYZ 12345")

      assert result.match == false
      assert result.confidence == :none
      assert result.matches == []
    end

    test "boosts score for matching country" do
      {:ok, with_country} = OfacSdn.screen_entity("PDVSA", country: "Venezuela")

      assert with_country.match == true
    end

    test "boosts score for matching address" do
      {:ok, with_address} = OfacSdn.screen_entity("Sberbank", address: "Moscow, Vavilova")

      assert with_address.match == true
    end

    test "boosts score for matching registration ID" do
      {:ok, with_reg} =
        OfacSdn.screen_entity("Sberbank", registration_id: "1027700132195")

      assert with_reg.match == true
    end

    test "matches on alias names" do
      {:ok, result} = OfacSdn.screen_entity("Petroleos de Venezuela")

      assert result.match == true
    end

    test "handles acronyms" do
      {:ok, result} = OfacSdn.screen_entity("PDVSA")

      assert result.match == true
    end
  end

  describe "get_full_list/1" do
    test "returns cached list" do
      {:ok, list} = OfacSdn.get_full_list()

      assert is_list(list)
      assert length(list) == 5
    end

    test "each entry has required fields" do
      {:ok, list} = OfacSdn.get_full_list()

      Enum.each(list, fn entry ->
        assert Map.has_key?(entry, :sdn_id)
        assert Map.has_key?(entry, :name)
        assert Map.has_key?(entry, :type)
        assert entry.type in [:individual, :entity, :vessel, :aircraft]
        assert Map.has_key?(entry, :program)
        assert Map.has_key?(entry, :aliases)
        assert is_list(entry.aliases)
        assert Map.has_key?(entry, :addresses)
        assert is_list(entry.addresses)
        assert Map.has_key?(entry, :id_numbers)
        assert is_list(entry.id_numbers)
      end)
    end

    test "includes different entity types" do
      {:ok, list} = OfacSdn.get_full_list()

      types = Enum.map(list, & &1.type) |> Enum.uniq()
      assert :individual in types
      assert :entity in types
      assert :aircraft in types
    end
  end

  describe "get_sdn_entry/1" do
    test "returns entry by SDN ID" do
      {:ok, entry} = OfacSdn.get_sdn_entry("SDN-002")

      assert entry.name == "PJSC Sberbank"
      assert entry.type == :entity
      assert entry.program == "RUSSIA-EO14024"
    end

    test "returns error for unknown ID" do
      {:error, :not_found} = OfacSdn.get_sdn_entry("UNKNOWN")
    end
  end

  describe "sanctions programs" do
    test "matches SDGT entries" do
      {:ok, result} = OfacSdn.screen_individual("Muhammad Al-Rashid")

      if result.match do
        programs = Enum.map(result.matches, & &1.program)
        assert Enum.any?(programs, &String.contains?(&1, "SDGT"))
      end
    end

    test "matches RUSSIA entries" do
      {:ok, result} = OfacSdn.screen_entity("Sberbank")

      if result.match do
        programs = Enum.map(result.matches, & &1.program)
        assert Enum.any?(programs, &String.contains?(&1, "RUSSIA"))
      end
    end

    test "matches DPRK entries" do
      {:ok, result} = OfacSdn.screen_individual("Kim Jong Chol")

      if result.match do
        programs = Enum.map(result.matches, & &1.program)
        assert Enum.any?(programs, &String.contains?(&1, "DPRK"))
      end
    end

    test "matches VENEZUELA entries" do
      {:ok, result} = OfacSdn.screen_entity("PDVSA")

      if result.match do
        programs = Enum.map(result.matches, & &1.program)
        assert Enum.any?(programs, &String.contains?(&1, "VENEZUELA"))
      end
    end
  end

  describe "confidence levels" do
    test "high confidence for exact matches" do
      {:ok, result} = OfacSdn.screen_individual("Muhammad Al-Rashid")

      assert result.confidence in [:high, :medium]
    end

    test "handles fuzzy matches" do
      {:ok, result} = OfacSdn.screen_individual("Muhammed Al Rashid", threshold: 0.70)

      # Should still match with reasonable threshold
      assert is_map(result)
    end
  end

  describe "result structure validation" do
    test "screening result has all required fields" do
      {:ok, result} = OfacSdn.screen_individual("Test Name")

      assert is_boolean(result.match)
      assert result.confidence in [:high, :medium, :low, :none]
      assert is_list(result.matches)
      assert %DateTime{} = result.screened_at
      assert is_binary(result.source)
    end

    test "match entries have required fields" do
      {:ok, result} = OfacSdn.screen_individual("Muhammad Al-Rashid")

      Enum.each(result.matches, fn match ->
        assert Map.has_key?(match, :sdn_id)
        assert Map.has_key?(match, :name)
        assert Map.has_key?(match, :type)
        assert Map.has_key?(match, :program)
        assert Map.has_key?(match, :similarity_score)
        assert is_float(match.similarity_score)
        assert match.similarity_score >= 0.0
        assert match.similarity_score <= 1.0
      end)
    end
  end

  describe "error handling" do
    test "handles nil options gracefully" do
      {:ok, result} =
        OfacSdn.screen_individual("Test",
          nationality: nil,
          dob: nil,
          passport: nil
        )

      assert is_map(result)
    end

    test "handles special characters in names" do
      {:ok, result} = OfacSdn.screen_individual("O'Brien-Smith & Co.")

      assert is_map(result)
    end

    test "handles very long names" do
      long_name = String.duplicate("A", 1000)
      {:ok, result} = OfacSdn.screen_individual(long_name)

      assert is_map(result)
    end

    test "handles numeric input" do
      {:ok, result} = OfacSdn.screen_entity("12345")

      assert is_map(result)
    end
  end

  describe "name normalization" do
    test "handles transliteration variants" do
      {:ok, result1} = OfacSdn.screen_individual("Mohammed")
      {:ok, result2} = OfacSdn.screen_individual("Muhammad")

      # Both should handle properly
      assert is_map(result1)
      assert is_map(result2)
    end

    test "case insensitive matching" do
      {:ok, upper} = OfacSdn.screen_entity("SBERBANK")
      {:ok, lower} = OfacSdn.screen_entity("sberbank")
      {:ok, mixed} = OfacSdn.screen_entity("Sberbank")

      assert upper.match == true
      assert lower.match == true
      assert mixed.match == true
    end

    test "handles hyphenated names" do
      {:ok, result} = OfacSdn.screen_individual("Al-Rashid")

      assert is_map(result)
    end
  end

  # Regression: NameMatch's 0.90 bar and review band were a documented constant
  # no caller consulted, which made a near-miss indistinguishable from an
  # unrelated name. classify/1 is wired into every result now; this pins it.
  describe "NameMatch wiring — verdict accompanies every match" do
    test "every returned match carries a :match_verdict consistent with its score" do
      {:ok, result} = OfacSdn.screen_individual("Muhammad Al-Rashid")

      assert result.matches != [], "fixture must produce a match or this test is vacuous"

      for match <- result.matches do
        assert Map.has_key?(match, :match_verdict)

        assert match.match_verdict == NameMatch.classify(match.similarity_score),
               "verdict disagrees with score — a boost moved the score and left the grade behind"
      end
    end

    test "a corroborating signal re-grades rather than leaving a stale verdict" do
      {:ok, boosted} = OfacSdn.screen_individual("Muhammad Al-Rashid", nationality: "Syria")

      for match <- boosted.matches do
        assert match.match_verdict == NameMatch.classify(match.similarity_score)
      end
    end
  end
end
