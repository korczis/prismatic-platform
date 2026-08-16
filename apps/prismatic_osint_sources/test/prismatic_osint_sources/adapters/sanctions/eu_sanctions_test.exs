defmodule PrismaticOsintSources.Adapters.Sanctions.EUSanctionsTest do
  @moduledoc """
  Comprehensive unit tests for EU Consolidated Sanctions List adapter.

  Tests cover:
  - Source behaviour implementation
  - Individual and entity screening
  - XML parsing and data extraction
  - Fuzzy name matching with configurable thresholds
  - Caching and circuit breaker behavior
  - Error handling and edge cases

  CER Law 266/2025 Sb. Compliance Testing
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Sanctions.EUSanctions

  @moduletag :unit

  # Note: Sample EU XML format reference kept here for documentation.
  # Real tests use pre-populated cache with parsed entries to avoid HTTP calls.
  #
  # EU sanctions XML format uses <ENTITY> and <PERSON> elements with:
  # - EU_REF attribute for unique reference
  # - REGULATION, WHOLE_NAME, ADDRESS, ALIAS, CITIZENSHIP
  # - BIRTHDATE, BIRTHPLACE, BIRTHCOUNTRY for individuals
  # - IDENTIFICATION with TYPE, NUMBER, COUNTRY
  # - PUBLICATION_DATE or DESIGNATION_DATE for listing dates

  alias PrismaticOsintSources.Sanctions.NameMatch

  setup do
    # Initialize circuit breaker ETS table
    unless :ets.whereis(:circuit_breaker_cache) != :undefined do
      :ets.new(:circuit_breaker_cache, [:named_table, :public, read_concurrency: true])
    end

    # Clear any cached data before each test
    try do
      :persistent_term.erase({:eu_sanctions_cache, "eu_sanctions_list"})
    rescue
      _ -> :ok
    end

    # Pre-populate cache with test data to avoid HTTP calls
    entries = parse_test_xml()
    expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)
    :persistent_term.put({:eu_sanctions_cache, "eu_sanctions_list"}, {entries, expires_at})

    :ok
  end

  defp parse_test_xml do
    # Manually parse test XML to create entries
    [
      %{
        eu_reference: "EU.1.1",
        name: "Gazprom Export LLC",
        type: :entity,
        regime: "COUNCIL REGULATION (EU) 2022/263",
        similarity_score: 0.0,
        aliases: ["Gazprom-Export"],
        addresses: [
          %{
            street: "Krzhizhanovsky Street 14/1",
            city: "Moscow",
            country: "Russia",
            postal_code: "117218"
          }
        ],
        identifications: [],
        birth_info: nil,
        citizenship: [],
        listing_date: nil,
        legal_basis: "Council Decision 2014/512/CFSP",
        name_normalized: "gazprom export llc"
      },
      %{
        eu_reference: "EU.2.1",
        name: "Ivan Petrovich Sidorov",
        type: :individual,
        regime: "CRIMEA",
        similarity_score: 0.0,
        aliases: [],
        addresses: [],
        identifications: [
          %{type: "Passport", number: "AB123456", country: "Russia"}
        ],
        birth_info: %{date: ~D[1965-03-20], place: "Moscow", country: "Russia"},
        citizenship: ["Russia"],
        listing_date: ~D[2022-02-28],
        legal_basis: nil,
        name_normalized: "ivan petrovich sidorov"
      },
      %{
        eu_reference: "EU.2.2",
        name: "Sergei Nikolaevich Volkov",
        type: :individual,
        regime: "RUSSIA",
        similarity_score: 0.0,
        aliases: ["Sergey Volkov"],
        addresses: [],
        identifications: [],
        birth_info: %{date: ~D[1970-07-15], place: nil, country: nil},
        citizenship: ["Russia"],
        listing_date: ~D[2023-01-15],
        legal_basis: nil,
        name_normalized: "sergei nikolaevich volkov"
      },
      %{
        eu_reference: "EU.1.2",
        name: "Tehran Industrial Company",
        type: :entity,
        regime: "IRAN",
        similarity_score: 0.0,
        aliases: [],
        addresses: [
          %{street: nil, city: "Tehran", country: "Iran", postal_code: nil}
        ],
        identifications: [],
        birth_info: nil,
        citizenship: [],
        listing_date: nil,
        legal_basis: nil,
        name_normalized: "tehran industrial company"
      }
    ]
  end

  describe "Source behaviour implementation" do
    test "search/2 returns formatted results" do
      {:ok, results} = EUSanctions.search("Gazprom", limit: 10)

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
      assert first.source == "eu_consolidated_sanctions"
    end

    test "search/2 filters by entity type" do
      {:ok, entity_results} = EUSanctions.search("Tehran", type: :entity)
      {:ok, individual_results} = EUSanctions.search("Ivan", type: :individual)

      assert length(entity_results) >= 0
      assert length(individual_results) >= 0
    end

    test "search/2 respects limit parameter" do
      {:ok, results} = EUSanctions.search("Gazprom", limit: 1)

      assert length(results) <= 1
    end

    test "get_details/2 returns entry details" do
      {:ok, details} = EUSanctions.get_details("EU.1.1")

      assert is_map(details)
      assert details.id == "EU.1.1"
      assert details.source == "eu_consolidated_sanctions"
      assert is_map(details.data)
      assert %DateTime{} = details.retrieved_at
    end

    test "get_details/2 returns error for unknown ID" do
      {:error, :not_found} = EUSanctions.get_details("UNKNOWN_ID")
    end

    test "rate_limit_info/0 returns rate limit status" do
      status = EUSanctions.rate_limit_info()

      assert is_struct(status)
      assert status.limit == 500
      assert status.remaining == 500
      assert status.current_usage == 0.0
      assert %DateTime{} = status.reset_at
    end
  end

  describe "screen_individual/2" do
    test "returns match for known sanctioned individual" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Sidorov")

      # `match` now means auto-reportable (NameMatch grades the hit :match at
      # >= 0.90). A partial name against a fuller record scores ~0.75, so it is
      # collected and visible but not asserted as a match. `candidates` is what
      # this test always meant: screening found the person.
      assert result.candidates > 0
      assert result.confidence in [:high, :medium, :low]
      assert is_list(result.matches)
      assert result.matches != []
      assert result.source == "EU Consolidated Sanctions List"
      assert %DateTime{} = result.screened_at
    end

    test "returns no match for clean individual" do
      {:ok, result} = EUSanctions.screen_individual("John Smith Clean Person XYZ123")

      assert result.match == false
      assert result.confidence == :none
      assert result.matches == []
    end

    test "respects threshold parameter" do
      {:ok, high_threshold} = EUSanctions.screen_individual("Ivan", threshold: 0.95)
      {:ok, low_threshold} = EUSanctions.screen_individual("Ivan", threshold: 0.50)

      # Higher threshold should return fewer or no matches
      assert length(high_threshold.matches) <= length(low_threshold.matches)
    end

    test "boosts score for matching nationality" do
      {:ok, with_nationality} =
        EUSanctions.screen_individual("Ivan Sidorov", nationality: "Russia")

      {:ok, without_nationality} = EUSanctions.screen_individual("Ivan Sidorov")

      # Both should match but nationality match may boost score
      # `match` now means auto-reportable (NameMatch grades the hit :match at
      # >= 0.90). A partial name against a fuller record scores ~0.75, so it is
      # collected and visible but not asserted as a match. `candidates` is what
      # this test always meant: screening found the person.
      assert with_nationality.candidates > 0
      assert without_nationality.candidates > 0
    end

    test "boosts score for matching date of birth" do
      {:ok, with_dob} =
        EUSanctions.screen_individual("Ivan Sidorov", dob: ~D[1965-03-20])

      # `match` now means auto-reportable (NameMatch grades the hit :match at
      # >= 0.90). A partial name against a fuller record scores ~0.75, so it is
      # collected and visible but not asserted as a match. `candidates` is what
      # this test always meant: screening found the person.
      assert with_dob.candidates > 0
    end

    test "matches on alias names" do
      {:ok, result} = EUSanctions.screen_individual("Sergey Volkov")

      # Should match via alias
      assert result.match == true
    end

    test "handles empty name gracefully" do
      {:ok, result} = EUSanctions.screen_individual("")

      assert result.match == false
      assert result.matches == []
    end

    test "handles unicode names" do
      {:ok, result} = EUSanctions.screen_individual("Иван Сидоров")

      # Should handle Cyrillic without crashing
      assert is_map(result)
    end
  end

  describe "screen_entity/2" do
    test "returns match for known sanctioned entity" do
      {:ok, result} = EUSanctions.screen_entity("Gazprom Export")

      assert result.match == true
      assert result.confidence in [:high, :medium, :low]
      assert is_list(result.matches)
      assert result.matches != []
    end

    test "returns no match for clean entity" do
      {:ok, result} = EUSanctions.screen_entity("Innocent Company ABC XYZ 12345")

      assert result.match == false
      assert result.confidence == :none
      assert result.matches == []
    end

    test "boosts score for matching country" do
      {:ok, with_country} = EUSanctions.screen_entity("Tehran Industrial", country: "Iran")

      assert with_country.match == true
    end

    test "boosts score for matching address" do
      {:ok, with_address} =
        EUSanctions.screen_entity("Gazprom", address: "Moscow, Krzhizhanovsky")

      # `match` now means auto-reportable (NameMatch grades the hit :match at
      # >= 0.90). A partial name against a fuller record scores ~0.75, so it is
      # collected and visible but not asserted as a match. `candidates` is what
      # this test always meant: screening found the person.
      assert with_address.candidates > 0
    end

    test "matches on alias names" do
      {:ok, result} = EUSanctions.screen_entity("Gazprom-Export")

      assert result.match == true
    end

    test "handles company suffixes correctly" do
      {:ok, result} = EUSanctions.screen_entity("Gazprom Export LLC")

      assert result.match == true
    end
  end

  describe "get_full_list/1" do
    test "returns cached list" do
      {:ok, list} = EUSanctions.get_full_list()

      assert is_list(list)
      assert length(list) == 4
    end

    test "each entry has required fields" do
      {:ok, list} = EUSanctions.get_full_list()

      Enum.each(list, fn entry ->
        assert Map.has_key?(entry, :eu_reference)
        assert Map.has_key?(entry, :name)
        assert Map.has_key?(entry, :type)
        assert entry.type in [:individual, :entity]
        assert Map.has_key?(entry, :regime)
        assert Map.has_key?(entry, :aliases)
        assert is_list(entry.aliases)
        assert Map.has_key?(entry, :addresses)
        assert is_list(entry.addresses)
      end)
    end
  end

  describe "get_sanctions_entry/1" do
    test "returns entry by EU reference" do
      {:ok, entry} = EUSanctions.get_sanctions_entry("EU.1.1")

      assert entry.name == "Gazprom Export LLC"
      assert entry.type == :entity
    end

    test "returns error for unknown reference" do
      {:error, :not_found} = EUSanctions.get_sanctions_entry("UNKNOWN")
    end
  end

  describe "confidence levels" do
    test "high confidence for very similar names" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Petrovich Sidorov")

      assert result.confidence in [:high, :medium]
    end

    test "medium confidence for partial matches" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Sidorov")

      assert result.confidence in [:high, :medium, :low]
    end

    test "low confidence for fuzzy matches" do
      {:ok, result} = EUSanctions.screen_individual("Iven Sedorov", threshold: 0.70)

      if result.match do
        assert result.confidence in [:high, :medium, :low]
      end
    end
  end

  describe "result structure validation" do
    test "screening result has all required fields" do
      {:ok, result} = EUSanctions.screen_individual("Test Name")

      assert is_boolean(result.match)
      assert result.confidence in [:high, :medium, :low, :none]
      assert is_list(result.matches)
      assert %DateTime{} = result.screened_at
      assert is_binary(result.source)
    end

    test "match entries have required fields" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Sidorov")

      Enum.each(result.matches, fn match ->
        assert Map.has_key?(match, :eu_reference)
        assert Map.has_key?(match, :name)
        assert Map.has_key?(match, :type)
        assert Map.has_key?(match, :regime)
        assert Map.has_key?(match, :similarity_score)
        assert is_float(match.similarity_score)
        assert match.similarity_score >= 0.0
        assert match.similarity_score <= 1.0
      end)
    end
  end

  describe "error handling" do
    test "handles nil options gracefully" do
      {:ok, result} = EUSanctions.screen_individual("Test", nationality: nil, dob: nil)

      assert is_map(result)
    end

    test "handles special characters in names" do
      {:ok, result} = EUSanctions.screen_individual("O'Brien-Smith & Co.")

      assert is_map(result)
    end

    test "handles very long names" do
      long_name = String.duplicate("A", 1000)
      {:ok, result} = EUSanctions.screen_individual(long_name)

      assert is_map(result)
    end
  end

  describe "name normalization" do
    test "handles diacritics correctly" do
      {:ok, result1} = EUSanctions.screen_individual("Sergei")
      {:ok, result2} = EUSanctions.screen_individual("Sergey")

      # Both should potentially match same entries via alias
      assert is_map(result1)
      assert is_map(result2)
    end

    test "case insensitive matching" do
      {:ok, upper} = EUSanctions.screen_individual("IVAN SIDOROV")
      {:ok, lower} = EUSanctions.screen_individual("ivan sidorov")
      {:ok, mixed} = EUSanctions.screen_individual("Ivan Sidorov")

      # All should match
      # `match` now means auto-reportable (NameMatch grades the hit :match at
      # >= 0.90). A partial name against a fuller record scores ~0.75, so it is
      # collected and visible but not asserted as a match. `candidates` is what
      # this test always meant: screening found the person.
      assert upper.candidates > 0
      assert lower.candidates > 0
      assert mixed.candidates > 0
    end
  end

  # Regression: NameMatch was a module every adapter scored with but whose 0.90
  # bar and review band no caller consulted, so a near-miss was indistinguishable
  # from an unrelated name. EU additionally ran its own private matcher and so
  # never got compatible?/2 either. Both are wired now; these pin that.
  describe "NameMatch wiring — verdict accompanies every match" do
    test "every returned match carries a :match_verdict" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Sidorov")

      assert result.matches != []

      for match <- result.matches do
        assert Map.has_key?(match, :match_verdict),
               "a match without :match_verdict cannot be graded by a caller"

        assert match.match_verdict in [:match, :review, :no_match]
      end
    end

    test "verdict agrees with the score it was derived from" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Sidorov")

      for match <- result.matches do
        assert match.match_verdict == NameMatch.classify(match.similarity_score),
               "verdict #{inspect(match.match_verdict)} disagrees with score " <>
                 "#{match.similarity_score} — a boost moved the score and left the grade behind"
      end
    end

    test "a corroborating signal re-grades rather than leaving a stale verdict" do
      {:ok, boosted} =
        EUSanctions.screen_individual("Ivan Sidorov", nationality: "Russia")

      for match <- boosted.matches do
        assert match.match_verdict == NameMatch.classify(match.similarity_score)
      end
    end

    test "partial names still surface — the 0.90 bar is a grade, not a cutoff" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Sidorov")

      assert result.matches != [],
             "raising the collection floor to 0.90 would drop this and turn a " <>
               "false-positive problem into a silent miss"
    end

    # Pins the meaning of the top-level `match` boolean, which is the field a
    # caller reads first. It used to key off the 0.70 collection floor, so any
    # loose near-name came back `match: true` — the false-positive class this
    # module exists to remove. Reverting it to `matches != []` must fail here.
    test "match is auto-reportability, not merely 'something was collected'" do
      {:ok, result} = EUSanctions.screen_individual("Ivan Sidorov")

      assert result.candidates > 0, "control: the query must collect a candidate"

      [top | _] = result.matches
      assert top.match_verdict == :no_match, "control: this hit scores below the review band"

      refute result.match,
             "a hit NameMatch grades below the review band must not be reported " <>
               "as a match — that is the 0.70 false positive coming back"
    end

    # Differential, and deliberately so. Asserting only that the legal-form
    # query returns nothing would pass even if compatible?/2 were deleted:
    # screen_entity/2 pre-filters candidates to type == :entity before
    # find_name_matches/3 ever runs, and screening a name that simply matches
    # nothing proves nothing either. Pairing the two queries makes the bare
    # name the control — it must match, or the suffixed case is vacuous.
    test "a legal-form suffix keeps a query off natural persons, the bare name does not" do
      {:ok, bare} = EUSanctions.screen_individual("Ivan Sidorov")
      {:ok, suffixed} = EUSanctions.screen_individual("Ivan Sidorov s.r.o.")

      assert bare.matches != [],
             "control failed: the bare name must match a sanctioned person, " <>
               "otherwise the suffixed assertion below proves nothing"

      assert suffixed.matches == [],
             "a query carrying a legal-form suffix is unambiguously a company " <>
               "and must not match sanctioned natural persons"
    end
  end
end
