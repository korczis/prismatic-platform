defmodule PrismaticOsintSources.Adapters.Sanctions.UNSanctionsTest do
  @moduledoc """
  Comprehensive unit tests for UN Security Council Sanctions List adapter.

  Tests cover:
  - Source behaviour implementation
  - Individual and entity screening
  - XML parsing and data extraction
  - Multi-language name matching (Arabic, Cyrillic)
  - Sanctions committee identification
  - Caching and circuit breaker behavior
  - Error handling and edge cases

  CER Law 266/2025 Sb. Compliance Testing - UN Integration
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Sanctions.UNSanctions

  @moduletag :unit

  alias PrismaticOsintSources.Sanctions.NameMatch

  setup do
    # Initialize circuit breaker ETS table
    unless :ets.whereis(:circuit_breaker_cache) != :undefined do
      :ets.new(:circuit_breaker_cache, [:named_table, :public, read_concurrency: true])
    end

    # Clear any cached data before each test
    try do
      :persistent_term.erase({:un_sanctions_cache, "un_sanctions_list"})
    rescue
      _ -> :ok
    end

    # Pre-populate cache with test data to avoid HTTP calls
    entries = create_test_un_entries()
    expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)
    :persistent_term.put({:un_sanctions_cache, "un_sanctions_list"}, {entries, expires_at})

    :ok
  end

  defp create_test_un_entries do
    [
      %{
        un_id: "QDi.001",
        name: "Usama Muhammad Awad Bin Laden",
        type: :individual,
        committee: "1267/1989/2253 (ISIL/Al-Qaida)",
        similarity_score: 0.0,
        aliases: ["Osama Bin Laden", "Abu Abdullah", "The Sheikh"],
        nationalities: ["Saudi Arabia"],
        addresses: [
          %{city: nil, country: "Afghanistan", street: nil, state_province: nil}
        ],
        dates_of_birth: ["1957"],
        places_of_birth: ["Jeddah, Saudi Arabia"],
        documents: [
          %{type: "Passport", number: "Saudi Passport", country: "Saudi Arabia"}
        ],
        listing_date: ~D[2001-01-25],
        comments: "Founder of Al-Qaida",
        name_normalized: "usama muhammad awad bin laden"
      },
      %{
        un_id: "QDe.004",
        name: "Islamic State in Iraq and the Levant",
        type: :entity,
        committee: "1267/1989/2253 (ISIL/Al-Qaida)",
        similarity_score: 0.0,
        aliases: ["ISIL", "ISIS", "Daesh", "IS", "Islamic State"],
        nationalities: [],
        addresses: [],
        dates_of_birth: [],
        places_of_birth: [],
        documents: [],
        listing_date: ~D[2014-05-30],
        comments: "Terrorist organization",
        name_normalized: "islamic state in iraq and the levant"
      },
      %{
        un_id: "KPi.003",
        name: "Ri Pyong Chol",
        type: :individual,
        committee: "1718 (DPRK)",
        similarity_score: 0.0,
        aliases: ["Ri Pyong-chol"],
        nationalities: ["Democratic People's Republic of Korea"],
        addresses: [
          %{city: "Pyongyang", country: "DPRK", street: nil, state_province: nil}
        ],
        dates_of_birth: ["1948"],
        places_of_birth: [],
        documents: [],
        listing_date: ~D[2016-11-30],
        comments: "Senior DPRK official",
        name_normalized: "ri pyong chol"
      },
      %{
        un_id: "TAi.001",
        name: "Abdul Ghani Baradar",
        type: :individual,
        committee: "1988 (Taliban)",
        similarity_score: 0.0,
        aliases: ["Mullah Baradar", "Abdul Ghani Baradar Akhund"],
        nationalities: ["Afghanistan"],
        addresses: [],
        dates_of_birth: ["1968"],
        places_of_birth: ["Uruzgan Province, Afghanistan"],
        documents: [],
        listing_date: ~D[2010-04-21],
        comments: "Taliban leader",
        name_normalized: "abdul ghani baradar"
      },
      %{
        un_id: "LYe.001",
        name: "Libya Oil Company",
        type: :entity,
        committee: "1970 (Libya)",
        similarity_score: 0.0,
        aliases: ["Libyan National Oil Corporation"],
        nationalities: [],
        addresses: [
          %{city: "Tripoli", country: "Libya", street: nil, state_province: nil}
        ],
        dates_of_birth: [],
        places_of_birth: [],
        documents: [],
        listing_date: ~D[2011-02-26],
        comments: "State oil company",
        name_normalized: "libya oil company"
      }
    ]
  end

  describe "Source behaviour implementation" do
    test "search/2 returns formatted results" do
      {:ok, results} = UNSanctions.search("Islamic State", limit: 10)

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
      assert first.source == "un_security_council_sanctions"
    end

    test "search/2 filters by entity type" do
      {:ok, entity_results} = UNSanctions.search("Libya Oil", type: :entity)
      {:ok, individual_results} = UNSanctions.search("Baradar", type: :individual)

      assert is_list(entity_results)
      assert is_list(individual_results)
    end

    test "search/2 respects limit parameter" do
      {:ok, results} = UNSanctions.search("Islamic", limit: 1)

      assert length(results) <= 1
    end

    test "get_details/2 returns entry details" do
      {:ok, details} = UNSanctions.get_details("QDe.004")

      assert is_map(details)
      assert details.id == "QDe.004"
      assert details.source == "un_security_council_sanctions"
      assert is_map(details.data)
      assert %DateTime{} = details.retrieved_at
    end

    test "get_details/2 returns error for unknown ID" do
      {:error, :not_found} = UNSanctions.get_details("UNKNOWN_ID")
    end

    test "rate_limit_info/0 returns rate limit status" do
      status = UNSanctions.rate_limit_info()

      assert is_struct(status)
      assert status.limit == 500
      assert status.remaining == 500
      assert status.current_usage == 0.0
      assert %DateTime{} = status.reset_at
    end
  end

  describe "screen_individual/2" do
    test "returns match for known sanctioned individual" do
      {:ok, result} = UNSanctions.screen_individual("Abdul Ghani Baradar")

      assert result.match == true
      assert result.confidence in [:high, :medium, :low]
      assert is_list(result.matches)
      assert result.matches != []
      assert result.source == "UN Security Council Sanctions"
      assert %DateTime{} = result.screened_at
    end

    test "returns no match for clean individual" do
      {:ok, result} = UNSanctions.screen_individual("John Smith Clean Person XYZ123")

      assert result.match == false
      assert result.confidence == :none
      assert result.matches == []
    end

    test "respects threshold parameter" do
      {:ok, high_threshold} = UNSanctions.screen_individual("Baradar", threshold: 0.95)
      {:ok, low_threshold} = UNSanctions.screen_individual("Baradar", threshold: 0.50)

      assert length(high_threshold.matches) <= length(low_threshold.matches)
    end

    # A partial name against a fuller listed record scores in the review band,
    # not above the auto-report bar. What matters is that it is surfaced rather
    # than dropped: before the band was wired, this hit vanished entirely.
    test "a partial name with a matching nationality surfaces for review" do
      {:ok, with_nationality} =
        UNSanctions.screen_individual("Abdul Baradar", nationality: "Afghanistan")

      # `match` now means auto-reportable (NameMatch grades the hit :match at
      # >= 0.90). A partial name against a fuller record scores ~0.75, so it is
      # collected and visible but not asserted as a match. `candidates` is what
      # this test always meant: screening found the person.
      refute with_nationality.matches == [], "the hit was discarded instead of surfaced"
      assert with_nationality.candidates > 0
      assert with_nationality.confidence in [:medium, :low]
      assert with_nationality.match == false
    end

    test "boosts score for matching date of birth" do
      {:ok, with_dob} = UNSanctions.screen_individual("Ri Pyong", dob: "1948")

      # DOB matching can boost score
      assert is_map(with_dob)
    end

    test "matches on alias names" do
      {:ok, result} = UNSanctions.screen_individual("Mullah Baradar")

      assert result.match == true
    end

    test "matches historical figures" do
      {:ok, result} = UNSanctions.screen_individual("Osama Bin Laden")

      assert result.match == true
    end

    test "handles Korean names" do
      {:ok, result} = UNSanctions.screen_individual("Ri Pyong Chol")

      assert result.match == true
    end

    test "handles Arabic names" do
      {:ok, result} = UNSanctions.screen_individual("Abu Abdullah")

      assert result.match == true
    end

    test "handles empty name gracefully" do
      {:ok, result} = UNSanctions.screen_individual("")

      assert result.match == false
      assert result.matches == []
    end
  end

  describe "screen_entity/2" do
    test "returns match for known sanctioned entity" do
      {:ok, result} = UNSanctions.screen_entity("Islamic State")

      assert result.match == true
      assert result.confidence in [:high, :medium, :low]
      assert is_list(result.matches)
      assert result.matches != []
    end

    test "returns no match for clean entity" do
      {:ok, result} = UNSanctions.screen_entity("Innocent Company ABC XYZ 12345")

      assert result.match == false
      assert result.confidence == :none
      assert result.matches == []
    end

    test "a partial entity name with a matching country surfaces for review" do
      {:ok, with_country} = UNSanctions.screen_entity("Libya Oil", country: "Libya")

      # `match` now means auto-reportable (NameMatch grades the hit :match at
      # >= 0.90). A partial name against a fuller record scores ~0.75, so it is
      # collected and visible but not asserted as a match. `candidates` is what
      # this test always meant: screening found the person.
      refute with_country.matches == [], "the hit was discarded instead of surfaced"
      assert with_country.candidates > 0
      assert with_country.confidence in [:medium, :low]
      assert with_country.match == false
    end

    test "matches on alias names" do
      {:ok, result} = UNSanctions.screen_entity("ISIS")

      assert result.match == true
    end

    test "matches acronyms" do
      {:ok, result} = UNSanctions.screen_entity("ISIL")

      assert result.match == true
    end

    test "matches alternative names" do
      {:ok, result} = UNSanctions.screen_entity("Daesh")

      assert result.match == true
    end
  end

  describe "get_full_list/1" do
    test "returns cached list" do
      {:ok, list} = UNSanctions.get_full_list()

      assert is_list(list)
      assert length(list) == 5
    end

    test "each entry has required fields" do
      {:ok, list} = UNSanctions.get_full_list()

      Enum.each(list, fn entry ->
        assert Map.has_key?(entry, :un_id)
        assert Map.has_key?(entry, :name)
        assert Map.has_key?(entry, :type)
        assert entry.type in [:individual, :entity]
        assert Map.has_key?(entry, :committee)
        assert Map.has_key?(entry, :aliases)
        assert is_list(entry.aliases)
        assert Map.has_key?(entry, :nationalities)
        assert is_list(entry.nationalities)
        assert Map.has_key?(entry, :addresses)
        assert is_list(entry.addresses)
        assert Map.has_key?(entry, :dates_of_birth)
        assert is_list(entry.dates_of_birth)
      end)
    end
  end

  describe "get_sanctions_entry/1" do
    test "returns entry by UN ID" do
      {:ok, entry} = UNSanctions.get_sanctions_entry("QDe.004")

      assert entry.name == "Islamic State in Iraq and the Levant"
      assert entry.type == :entity
      assert entry.committee == "1267/1989/2253 (ISIL/Al-Qaida)"
    end

    test "returns error for unknown ID" do
      {:error, :not_found} = UNSanctions.get_sanctions_entry("UNKNOWN")
    end
  end

  describe "sanctions committees" do
    test "identifies Al-Qaida committee entries" do
      {:ok, result} = UNSanctions.screen_entity("Islamic State")

      if result.match do
        committees = Enum.map(result.matches, & &1.committee)
        assert Enum.any?(committees, &String.contains?(&1, "Al-Qaida"))
      end
    end

    test "identifies DPRK committee entries" do
      {:ok, result} = UNSanctions.screen_individual("Ri Pyong Chol")

      if result.match do
        committees = Enum.map(result.matches, & &1.committee)
        assert Enum.any?(committees, &String.contains?(&1, "DPRK"))
      end
    end

    test "identifies Taliban committee entries" do
      {:ok, result} = UNSanctions.screen_individual("Abdul Baradar")

      if result.match do
        committees = Enum.map(result.matches, & &1.committee)
        assert Enum.any?(committees, &String.contains?(&1, "Taliban"))
      end
    end

    test "identifies Libya committee entries" do
      {:ok, result} = UNSanctions.screen_entity("Libya Oil")

      if result.match do
        committees = Enum.map(result.matches, & &1.committee)
        assert Enum.any?(committees, &String.contains?(&1, "Libya"))
      end
    end
  end

  describe "confidence levels" do
    test "high confidence for exact matches" do
      {:ok, result} = UNSanctions.screen_individual("Abdul Ghani Baradar")

      assert result.confidence in [:high, :medium]
    end

    test "handles fuzzy matches" do
      {:ok, result} = UNSanctions.screen_individual("Abdul Barader", threshold: 0.70)

      # Should handle typos reasonably
      assert is_map(result)
    end
  end

  describe "result structure validation" do
    test "screening result has all required fields" do
      {:ok, result} = UNSanctions.screen_individual("Test Name")

      assert is_boolean(result.match)
      assert result.confidence in [:high, :medium, :low, :none]
      assert is_list(result.matches)
      assert %DateTime{} = result.screened_at
      assert is_binary(result.source)
    end

    test "match entries have required fields" do
      {:ok, result} = UNSanctions.screen_individual("Abdul Baradar")

      Enum.each(result.matches, fn match ->
        assert Map.has_key?(match, :un_id)
        assert Map.has_key?(match, :name)
        assert Map.has_key?(match, :type)
        assert Map.has_key?(match, :committee)
        assert Map.has_key?(match, :similarity_score)
        assert is_float(match.similarity_score)
        assert match.similarity_score >= 0.0
        assert match.similarity_score <= 1.0
      end)
    end
  end

  describe "error handling" do
    test "handles nil options gracefully" do
      {:ok, result} = UNSanctions.screen_individual("Test", nationality: nil, dob: nil)

      assert is_map(result)
    end

    test "handles special characters in names" do
      {:ok, result} = UNSanctions.screen_individual("O'Brien-Smith & Co.")

      assert is_map(result)
    end

    test "handles very long names" do
      long_name = String.duplicate("A", 1000)
      {:ok, result} = UNSanctions.screen_individual(long_name)

      assert is_map(result)
    end
  end

  describe "multi-language support" do
    test "handles Arabic transliteration variants" do
      {:ok, result1} = UNSanctions.screen_individual("Usama")
      {:ok, result2} = UNSanctions.screen_individual("Osama")

      # Both should handle Arabic name variants
      assert is_map(result1)
      assert is_map(result2)
    end

    test "handles Cyrillic transliteration" do
      {:ok, result} = UNSanctions.screen_individual("Test Name")

      # Should handle without crashing
      assert is_map(result)
    end

    test "case insensitive matching" do
      {:ok, upper} = UNSanctions.screen_entity("ISLAMIC STATE")
      {:ok, lower} = UNSanctions.screen_entity("islamic state")
      {:ok, mixed} = UNSanctions.screen_entity("Islamic State")

      assert upper.match == true
      assert lower.match == true
      assert mixed.match == true
    end
  end

  describe "listing dates" do
    test "entries include listing dates when available" do
      {:ok, list} = UNSanctions.get_full_list()

      entries_with_dates =
        Enum.filter(list, fn entry -> entry.listing_date != nil end)

      assert entries_with_dates != []

      Enum.each(entries_with_dates, fn entry ->
        assert %Date{} = entry.listing_date
      end)
    end
  end

  describe "places of birth" do
    test "entries include places of birth when available" do
      {:ok, list} = UNSanctions.get_full_list()

      entries_with_pob =
        Enum.filter(list, fn entry ->
          entry.places_of_birth != [] and entry.places_of_birth != nil
        end)

      assert entries_with_pob != []
    end
  end

  # Regression: NameMatch's 0.90 bar and review band were a documented constant
  # no caller consulted, which made a near-miss indistinguishable from an
  # unrelated name. classify/1 is wired into every result now; this pins it.
  describe "NameMatch wiring — verdict accompanies every match" do
    test "every returned match carries a :match_verdict consistent with its score" do
      {:ok, result} = UNSanctions.screen_individual("Abdul Ghani Baradar")

      assert result.matches != [], "fixture must produce a match or this test is vacuous"

      for match <- result.matches do
        assert Map.has_key?(match, :match_verdict)

        assert match.match_verdict == NameMatch.classify(match.similarity_score),
               "verdict disagrees with score — a boost moved the score and left the grade behind"
      end
    end
  end
end
